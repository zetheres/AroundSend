use axum::{body::Body,extract::{ConnectInfo,Query,State as S},http::StatusCode,routing::{get,post},Json,Router};
use futures_util::StreamExt;
use serde_json::{json,Value};
use std::{collections::HashMap,net::*,sync::{Arc,Mutex,atomic::{AtomicBool,Ordering::SeqCst}}};
use tauri::{AppHandle,Emitter,Manager,State};
use tauri_plugin_fs::{FilePath,FsExt,OpenOptions};
use tokio::{io::AsyncWriteExt,sync::oneshot};

const PORT:u16=53317;
const GROUP:Ipv4Addr=Ipv4Addr::new(224,0,0,167);
struct File{name:String,size:u64,token:String}
struct Session{id:String,ip:IpAddr,files:HashMap<String,File>,done:u64,total:u64}
#[derive(Default)]
struct Shared{alias:Mutex<String>,fp:String,udp:Mutex<Option<Arc<tokio::net::UdpSocket>>>,
 ask:Mutex<Option<oneshot::Sender<bool>>>,session:Mutex<Option<Session>>,stop:AtomicBool,paused:AtomicBool}
type St=Arc<Shared>;
#[derive(Clone)] struct Ctx{st:St,app:AppHandle}

fn info(s:&Shared,announce:bool)->Value{json!({"alias":*s.alias.lock().unwrap(),"version":"2.0",
 "deviceType":if cfg!(mobile){"mobile"}else{"desktop"},"deviceModel":std::env::consts::OS,
 "fingerprint":s.fp,"port":PORT,"protocol":"http","download":false,"announce":announce})}
fn peer(c:&Ctx,v:&Value,ip:IpAddr){
 if v["fingerprint"].as_str()==Some(c.st.fp.as_str()){return}
 let _=c.app.emit("peer",json!({"alias":v["alias"],"model":v["deviceModel"],"kind":v["deviceType"],"ip":ip.to_string(),"port":v["port"].as_u64().unwrap_or(PORT as u64)}));
}
async fn announce(st:&St){let u=st.udp.lock().unwrap().clone();if let Some(u)=u{let _=u.send_to(info(st,true).to_string().as_bytes(),(GROUP,PORT)).await;}}

async fn register(S(c):S<Ctx>,ConnectInfo(a):ConnectInfo<SocketAddr>,Json(v):Json<Value>)->Json<Value>{peer(&c,&v,a.ip());Json(info(&c.st,false))}
async fn prepare(S(c):S<Ctx>,ConnectInfo(a):ConnectInfo<SocketAddr>,Json(v):Json<Value>)->Result<Json<Value>,StatusCode>{
 let (tx,rx)=oneshot::channel();
 {let mut ask=c.st.ask.lock().unwrap();
  if ask.as_ref().is_some_and(|t|!t.is_closed())||c.st.session.lock().unwrap().is_some(){return Err(StatusCode::CONFLICT)}
  *ask=Some(tx);}
 let mut files=HashMap::new();let mut list=vec![];let mut tokens=serde_json::Map::new();
 for (id,f) in v["files"].as_object().ok_or(StatusCode::BAD_REQUEST)?{
  let name=f["fileName"].as_str().and_then(|n|n.rsplit(['/','\\']).next()).filter(|n|!n.is_empty()&&*n!="..").unwrap_or("file").to_string();
  let size=f["size"].as_u64().unwrap_or(0);let token=uuid::Uuid::new_v4().to_string();
  list.push(json!({"name":name,"size":size}));tokens.insert(id.clone(),json!(token));
  files.insert(id.clone(),File{name,size,token});}
 let _=c.app.emit("offer",json!({"alias":v["info"]["alias"],"files":list}));
 if !matches!(tokio::time::timeout(std::time::Duration::from_secs(120),rx).await,Ok(Ok(true))){return Err(StatusCode::FORBIDDEN)}
 let id=uuid::Uuid::new_v4().to_string();let total=files.values().map(|f|f.size).sum();
 c.st.stop.store(false,SeqCst);
 *c.st.session.lock().unwrap()=Some(Session{id:id.clone(),ip:a.ip(),files,done:0,total});
 Ok(Json(json!({"sessionId":id,"files":tokens})))
}
async fn upload(S(c):S<Ctx>,ConnectInfo(a):ConnectInfo<SocketAddr>,Query(q):Query<HashMap<String,String>>,body:Body)->StatusCode{
 let name={let g=c.st.session.lock().unwrap();g.as_ref().filter(|s|s.ip==a.ip()&&q.get("sessionId")==Some(&s.id))
  .and_then(|s|s.files.get(q.get("fileId")?).filter(|f|q.get("token")==Some(&f.token))).map(|f|f.name.clone())};
 let Some(name)=name else{return StatusCode::FORBIDDEN};
 let Ok(dir)=c.app.path().download_dir() else{return StatusCode::INTERNAL_SERVER_ERROR};
 let _=tokio::fs::create_dir_all(&dir).await;
 let mut p=dir.join(&name);let mut n=1;while p.exists(){p=dir.join(format!("{n}-{name}"));n+=1;}
 let Ok(mut out)=tokio::fs::File::create(&p).await else{return StatusCode::INTERNAL_SERVER_ERROR};
 let mut st=body.into_data_stream();let mut ok=true;
 while let Some(chunk)=st.next().await{
  let Ok(b)=chunk else{ok=false;break};
  if c.st.stop.load(SeqCst)||out.write_all(&b).await.is_err(){ok=false;break}
  let pr=c.st.session.lock().unwrap().as_mut().map(|s|{s.done+=b.len() as u64;(s.done,s.total)});
  if let Some((done,total))=pr{let _=c.app.emit("progress",json!({"done":done,"total":total}));}}
 if !ok||out.flush().await.is_err(){let _=tokio::fs::remove_file(&p).await;*c.st.session.lock().unwrap()=None;let _=c.app.emit("cancelled",());return StatusCode::INTERNAL_SERVER_ERROR}
 let mut g=c.st.session.lock().unwrap();
 if let Some(s)=g.as_mut(){s.files.remove(&q["fileId"]);if s.files.is_empty(){*g=None;let _=c.app.emit("received",());}}
 StatusCode::OK
}
async fn cancel_remote(S(c):S<Ctx>,ConnectInfo(a):ConnectInfo<SocketAddr>){
 let mut g=c.st.session.lock().unwrap();
 if g.as_ref().is_some_and(|s|s.ip==a.ip()){*g=None;c.st.stop.store(true,SeqCst);let _=c.app.emit("cancelled",());}
}
#[tauri::command]
async fn start(app:AppHandle,st:State<'_,St>,alias:String)->Result<String,String>{
 *st.alias.lock().unwrap()=alias;let e=|x:std::io::Error|x.to_string();
 let ip=UdpSocket::bind("0.0.0.0:0").and_then(|s|{s.connect((GROUP,PORT))?;s.local_addr()}).map(|a|a.ip().to_string()).unwrap_or_default();
 if st.udp.lock().unwrap().is_some(){return Ok(ip)}
 let c=Ctx{st:st.inner().clone(),app};
 let l=tokio::net::TcpListener::bind(("0.0.0.0",PORT)).await.map_err(e)?;
 let r=Router::new().route("/api/localsend/v2/info",get(|S(c):S<Ctx>|async move{Json(info(&c.st,false))}))
  .route("/api/localsend/v2/register",post(register)).route("/api/localsend/v2/prepare-upload",post(prepare))
  .route("/api/localsend/v2/upload",post(upload)).route("/api/localsend/v2/cancel",post(cancel_remote)).with_state(c.clone());
 tokio::spawn(async move{let _=axum::serve(l,r.into_make_service_with_connect_info::<SocketAddr>()).await;});
 let s=socket2::Socket::new(socket2::Domain::IPV4,socket2::Type::DGRAM,None).map_err(e)?;
 s.set_reuse_address(true).map_err(e)?;s.bind(&SocketAddr::from(([0,0,0,0],PORT)).into()).map_err(e)?;
 let _=s.join_multicast_v4(&GROUP,&Ipv4Addr::UNSPECIFIED);s.set_nonblocking(true).map_err(e)?;
 let u=Arc::new(tokio::net::UdpSocket::from_std(s.into()).map_err(e)?);
 *c.st.udp.lock().unwrap()=Some(u.clone());announce(&c.st).await;
 tokio::spawn(async move{let mut buf=[0u8;4096];loop{
  let Ok((n,a))=u.recv_from(&mut buf).await else{continue};
  let Ok(v)=serde_json::from_slice::<Value>(&buf[..n]) else{continue};
  if v["fingerprint"].as_str()==Some(c.st.fp.as_str()){continue}
  peer(&c,&v,a.ip());
  if v["announce"]==true{let url=format!("http://{}:{}/api/localsend/v2/register",a.ip(),v["port"].as_u64().unwrap_or(PORT as u64));
   let body=info(&c.st,false);tokio::spawn(async move{let _=reqwest::Client::new().post(url).json(&body).send().await;});}}});
 Ok(ip)
}
#[tauri::command] fn rename(st:State<'_,St>,alias:String){*st.alias.lock().unwrap()=alias}
#[tauri::command] async fn scan(st:State<'_,St>)->Result<(),String>{announce(st.inner()).await;Ok(())}
#[tauri::command] async fn probe(app:AppHandle,st:State<'_,St>,ip:String)->Result<(),String>{
 let ip:IpAddr=ip.parse().map_err(|_|"Invalid IP address")?;
 let v:Value=reqwest::Client::new().get(format!("http://{ip}:{PORT}/api/localsend/v2/info")).timeout(std::time::Duration::from_secs(3)).send().await.map_err(|_|"No device found")?.json().await.map_err(|e|e.to_string())?;
 peer(&Ctx{st:st.inner().clone(),app},&v,ip);Ok(())}
#[tauri::command] fn respond(st:State<'_,St>,ok:bool){if let Some(t)=st.ask.lock().unwrap().take(){let _=t.send(ok);}}
#[tauri::command] fn pause(st:State<'_,St>,on:bool){st.paused.store(on,SeqCst)}
#[tauri::command] fn folder(path:String)->Result<Vec<String>,String>{
 let mut out=vec![];let mut dirs=vec![std::path::PathBuf::from(path)];
 while let Some(d)=dirs.pop(){for e in std::fs::read_dir(d).map_err(|e|e.to_string())?.flatten(){
  let Ok(t)=e.file_type() else{continue};
  if t.is_dir(){dirs.push(e.path())}else if t.is_file(){out.push(e.path().to_string_lossy().into_owned())}}}
 Ok(out)}
#[tauri::command] fn cancel(st:State<'_,St>){respond(st.clone(),false);st.stop.store(true,SeqCst);st.paused.store(false,SeqCst);*st.session.lock().unwrap()=None;}
fn open(app:&AppHandle,path:&str)->Result<std::fs::File,String>{
 let mut o=OpenOptions::new();o.read(true);
 app.fs().open(path.parse::<FilePath>().map_err(|e|e.to_string())?,o).map_err(|e|e.to_string())}
#[tauri::command] fn size(app:AppHandle,path:String)->Result<u64,String>{Ok(open(&app,&path)?.metadata().map_err(|e|e.to_string())?.len())}
#[tauri::command] fn text_file(app:AppHandle,text:String)->Result<String,String>{
 let d=app.path().app_cache_dir().map_err(|e|e.to_string())?;std::fs::create_dir_all(&d).map_err(|e|e.to_string())?;
 let p=d.join(format!("text-{}.txt",&uuid::Uuid::new_v4().to_string()[..8]));std::fs::write(&p,text).map_err(|e|e.to_string())?;
 Ok(p.to_string_lossy().into())}
#[tauri::command]
async fn send(app:AppHandle,st:State<'_,St>,ip:String,port:u16,paths:Vec<String>)->Result<(),String>{
 let e=|x:reqwest::Error|x.to_string();let st=st.inner().clone();st.stop.store(false,SeqCst);st.paused.store(false,SeqCst);
 let mut files=serde_json::Map::new();let mut list=vec![];let mut total=0;
 for (i,p) in paths.iter().enumerate(){
  let f=open(&app,p)?;let len=f.metadata().map_err(|e|e.to_string())?.len();total+=len;
  #[cfg(mobile)] let found=app.path().file_name(p);
  #[cfg(desktop)] let found=std::path::Path::new(p).file_name().map(|n|n.to_string_lossy().into_owned());
  let name=found.unwrap_or_else(||format!("file-{i}"));
  files.insert(i.to_string(),json!({"id":i.to_string(),"fileName":name,"size":len,"fileType":"application/octet-stream"}));
  list.push((i.to_string(),f,len));}
 let base=format!("http://{ip}:{port}/api/localsend/v2");let http=reqwest::Client::new();
 let r=http.post(format!("{base}/prepare-upload")).json(&json!({"info":info(&st,false),"files":files})).send().await.map_err(e)?;
 if !r.status().is_success(){return Err(format!("Declined or busy ({})",r.status()))}
 let r:Value=r.json().await.map_err(e)?;let sid=r["sessionId"].as_str().unwrap_or("").to_string();
 if st.stop.load(SeqCst){return Err("Cancelled".into())}
 let _=app.emit("accepted",());let done=Arc::new(std::sync::atomic::AtomicU64::new(0));
 for (id,f,len) in list{
  let Some(token)=r["files"][&id].as_str() else{continue};
  let (a,s,d)=(app.clone(),st.clone(),done.clone());
  let stream=tokio_util::io::ReaderStream::with_capacity(tokio::fs::File::from_std(f),1<<18)
   .then({let s=st.clone();move|c|{let s=s.clone();async move{while s.paused.load(SeqCst)&&!s.stop.load(SeqCst){tokio::time::sleep(std::time::Duration::from_millis(100)).await;}c}}}).map(move|c|{
   if s.stop.load(SeqCst){return Err(std::io::Error::other("cancelled"))}
   if let Ok(b)=&c{let done=d.fetch_add(b.len() as u64,SeqCst)+b.len() as u64;let _=a.emit("progress",json!({"done":done,"total":total}));}c});
  let res=http.post(format!("{base}/upload")).query(&[("sessionId",sid.as_str()),("fileId",&id),("token",token)])
   .header("content-length",len).body(reqwest::Body::wrap_stream(stream)).send().await.and_then(|r|r.error_for_status());
  if let Err(x)=res{let _=http.post(format!("{base}/cancel")).query(&[("sessionId",&sid)]).send().await;return Err(x.to_string())}}
 Ok(())
}
#[cfg_attr(mobile,tauri::mobile_entry_point)]
pub fn run(){
 let st:St=Arc::new(Shared{fp:uuid::Uuid::new_v4().to_string(),..Default::default()});
 tauri::Builder::default().plugin(tauri_plugin_dialog::init()).plugin(tauri_plugin_fs::init()).manage(st)
  .invoke_handler(tauri::generate_handler![start,rename,scan,probe,respond,cancel,size,text_file,send,pause,folder])
  .run(tauri::generate_context!()).expect("run failed");
}
