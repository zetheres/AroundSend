const T_=window.__TAURI__,call=T_.core.invoke,on=T_.event.listen;
let paths=[],size0=0,t0=0;
const name=()=>O['Device name'];
call('start',{alias:name()}).then(ip=>{S.ip=ip;draw()}).catch(e=>box('<p>'+esc(e)+'</p>'));
document.addEventListener('change',e=>{if(e.target.dataset.k=='Device name')call('rename',{alias:name()})});
on('peer',({payload:p})=>{const i=PEERS.findIndex(x=>x.ip==p.ip);const v={n:p.alias,os:p.model||p.kind,id:p.ip.split('.').pop(),ip:p.ip,port:p.port,t:p.kind=='mobile'?'mob':'pc'};i<0?PEERS.push(v):PEERS[i]=v;if(!$('#modal').innerHTML)draw()});
async function addPaths(list){for(const path of list){const n=await T_.path.basename(path);const b=await call('size',{path});S.files.push([n,+(b/1e9).toFixed(3)||.001]);paths.push(path)}S.tab='Send';draw()}
on('tauri://drag-drop',e=>addPaths(e.payload.paths));
function progressScreen(peer,files,inc){transfer(peer,files,inc);clearInterval(timer);t0=Date.now();$('[data-a=drop]')?.remove();if(inc)$('[data-a=pause]')?.remove()}
on('progress',({payload:{done,total}})=>{if(!$('#pct'))return;const s=(Date.now()-t0)/1000||1,q=total?done/total*100:0,sp=done/s;$('#pct').textContent=Math.floor(q)+'%';$('#ring').style.setProperty('--p',q);
$('#st').innerHTML=[['Speed',(sp/1e6).toFixed(1)+' MB/s'],['Transferred',(done/1e9).toFixed(2)+' / '+(total/1e9).toFixed(2)+' GB'],['Elapsed',sec(s)],['Remaining',sec(sp?(total-done)/sp:0)]].map(x=>`<div><p class="mu">${x[0]}</p>${x[1]}</div>`).join('')});
function finished(files,peer){if(O['Save to history'])files.forEach(f=>S.hist.unshift([f[0],`${f[1]} GB, ${peer}`]));draw();box('<h2>Transfer complete</h2>')}
on('offer',({payload:o})=>{from=o.alias;pend=o.files.map(f=>[f.name,+(f.size/1e9).toFixed(3)||.001]);if(O['Quick save']||(O['Quick save for favorites']&&S.fav.includes(from)))accept();else{offer();$('[data-a=options]')?.remove()}});
function accept(){progressScreen(from,pend,true);call('respond',{ok:true})}
on('received',()=>finished(pend,from));
on('cancelled',()=>box('<p>Transfer cancelled.</p>'));
document.addEventListener('click',async e=>{const b=e.target.closest('button');if(!b)return;const d=b.dataset,a=d.a;const mine=()=>e.stopImmediatePropagation();
if(d.add=='Folder'&&S.view=='desk'){mine();const r=await T_.dialog.open({directory:true});if(r)addPaths(await call('folder',{path:r}))}
else if(d.add&&d.add!='Text'){mine();if(d.add=='Paste'){const v=await navigator.clipboard.readText().catch(()=>'');if(v)addPaths([await call('text_file',{text:v})]);return}
const r=await T_.dialog.open({multiple:true,directory:false});if(r)addPaths([].concat(r))}
else if(a=='text'){mine();const v=$('#in').value.trim();modal('');if(v)addPaths([await call('text_file',{text:v})])}
else if(d.rm){paths.splice(d.rm,1)}
else if(d.send){mine();const p=PEERS.find(x=>x.n==d.send);if(p)sendAll([p])}
else if(a=='sendmany'){mine();const k=[...document.querySelectorAll('.pk:checked')].map(x=>x.value);modal('');sendAll(PEERS.filter(p=>k.includes(p.n)))}
else if(a=='pause'){call('pause',{on:!T.paused})}
else if(a=='upd'||a=='doupd'){mine();checkUpdate()}
else if(a=='ok'){mine();accept()}
else if(a=='stop'&&($('#pct')||$('.offer'))){call('cancel')}
else if(a=='scan'){call('scan')}
else if(a=='ip'){mine();modal(`<h2>Send to IP address</h2><input id="in" placeholder="192.168.0.20"><div class="acts">${btn('stop','Cancel')}${btn('probe','Find','pri')}</div>`)}
else if(a=='probe'){mine();const ip=$('#in').value.trim();modal('');call('probe',{ip}).catch(x=>box('<p>'+esc(x)+'</p>'))}
},true);
async function sendAll(list){if(!paths.length||!list.length)return box('<p>Select something and a device first.</p>');
const files=[...S.files],sel=[...paths],failed=[];
for(const p of list){wait={peer:p.n,label:p.n};waiting();$('[data-a=accepted]').remove();
const off=await on('accepted',()=>{wait=null;progressScreen(p.n,files,false)});
try{await call('send',{ip:p.ip,port:p.port,paths:sel});if(O['Save to history'])files.forEach(f=>S.hist.unshift([f[0],`${f[1]} GB, ${p.n}`]))}catch(e){failed.push(p.n+': '+e)}off();wait=null}
if(!failed.length){S.files.splice(0);paths=[]}draw();box(failed.length?'<p>'+failed.map(esc).join('<br>')+'</p>':'<h2>Transfer complete</h2>')}
async function checkUpdate(){try{const r=await(await fetch(REPO.replace('github.com','api.github.com/repos')+'/releases/latest')).json();const v=(r.tag_name||'').replace(/^v/,'');
box(v&&v!=S.ver?`<h2>Update ${esc(v)} available</h2><p>${REPO}/releases</p>`:'<p>You are up to date.</p>')}catch(e){box('<p>Could not check for updates.</p>')}}
// keep settings, history and favorites between launches
const KEEP='aroundsend.state';
try{const v=JSON.parse(localStorage.getItem(KEEP));if(v){Object.assign(O,v.o);S.hist=v.hist;S.fav=v.fav}else{S.hist=[];S.fav=[]}}catch(e){}
const draw0=draw;draw=()=>{draw0();try{localStorage.setItem(KEEP,JSON.stringify({o:O,hist:S.hist,fav:S.fav}))}catch(e){}};
draw();
