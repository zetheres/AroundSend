import 'dart:async';import 'dart:convert';import 'dart:io';import 'dart:math';
import 'package:flutter/foundation.dart';import 'package:path_provider/path_provider.dart';
const port=53317;final group=InternetAddress('224.0.0.167');
class Peer{final String name,ip,os;final int port;final bool mobile;Peer(this.name,this.ip,this.os,this.port,this.mobile);}
class Net extends ChangeNotifier{
  String alias='Swift Otter';final fp='${Random().nextInt(1<<32)}${DateTime.now().microsecondsSinceEpoch}';
  final peers=<String,Peer>{};HttpServer? server;RawDatagramSocket? udp;
  Future<bool> Function(String from,int count,int bytes)? ask;
  void Function(String who,bool incoming)? began;void Function(List<String> names,String who)? got;
  int done=0,total=0;bool busy=false,cancelled=false,paused=false;
  Future<void> probe(String ip)async{final c=HttpClient()..connectionTimeout=const Duration(seconds:3);
    try{final q=await c.get(ip,port,'/api/localsend/v2/info');final r=await q.close();_peer(jsonDecode(await utf8.decodeStream(r)),ip);}finally{c.close();}}
  Map info(bool a)=>{'alias':alias,'version':'2.0','deviceType':Platform.isAndroid?'mobile':'desktop','deviceModel':Platform.operatingSystem,'fingerprint':fp,'port':port,'protocol':'http','download':false,'announce':a};
  void _peer(Map m,String ip){if(m['fingerprint']==fp)return;peers[ip]=Peer('${m['alias']}',ip,'${m['deviceModel']??''}',m['port']??port,m['deviceType']=='mobile');notifyListeners();}
  void announce(){udp?.send(utf8.encode(jsonEncode(info(true))),group,port);}
  Future<void> start()async{
    server=await HttpServer.bind(InternetAddress.anyIPv4,port);server!.listen(_handle);
    udp=await RawDatagramSocket.bind(InternetAddress.anyIPv4,port,reuseAddress:true);
    try{udp!.joinMulticast(group);}catch(_){}
    udp!.listen((_){final d=udp?.receive();if(d==null)return;try{final m=jsonDecode(utf8.decode(d.data));if(m['fingerprint']==fp)return;_peer(m,d.address.address);if(m['announce']==true)_post(d.address.address,m['port']??port,'register',info(false)).catchError((_)=>'');}catch(_){}});
    announce();notifyListeners();}
  Future<void> stop()async{await server?.close(force:true);udp?.close();server=null;udp=null;busy=false;notifyListeners();}
  Future<String> _post(String ip,int p,String path,Map body)async{final c=HttpClient()..connectionTimeout=const Duration(seconds:4);
    try{final q=await c.post(ip,p,'/api/localsend/v2/$path');q.headers.contentType=ContentType.json;q.add(utf8.encode(jsonEncode(body)));final r=await q.close();final t=await utf8.decodeStream(r);if(r.statusCode!=200)throw 'Declined or busy (${r.statusCode})';return t;}finally{c.close();}}
  Map<String,String> _names={},_tokens={};String _sid='',_from='',_ip='';final _saved=<String>[];
  Future<void> _handle(HttpRequest q)async{
    final path=q.uri.pathSegments.last,ip=q.connectionInfo!.remoteAddress.address,res=q.response;
    try{
      if(path=='info'){res.write(jsonEncode(info(false)));}
      else if(path=='register'){_peer(jsonDecode(await utf8.decodeStream(q)),ip);res.write(jsonEncode(info(false)));}
      else if(path=='prepare-upload'){
        final m=jsonDecode(await utf8.decodeStream(q));final files=m['files'] as Map;
        if(busy){res.statusCode=409;}else{busy=true;cancelled=false;_from='${m['info']['alias']}';
          final bytes=files.values.fold<int>(0,(s,f)=>s+(f['size'] as int));
          if(await ask?.call(_from,files.length,bytes)!=true){busy=false;res.statusCode=403;}else{
            _ip=ip;_sid='$fp-$bytes';done=0;total=bytes;_saved.clear();
            _names={for(final e in files.entries)'${e.key}':'${e.value['fileName']}'.split(RegExp(r'[/\\]')).last};
            _tokens={for(final k in _names.keys)k:'${Random.secure().nextInt(1<<32)}'};
            began?.call(_from,true);res.write(jsonEncode({'sessionId':_sid,'files':_tokens}));}}}
      else if(path=='upload'){
        final p=q.uri.queryParameters,id=p['fileId'];
        if(ip!=_ip||p['sessionId']!=_sid||_tokens[id]==null||p['token']!=_tokens[id]){res.statusCode=403;}else{
          final dir=(Platform.isAndroid?await getExternalStorageDirectory():await getDownloadsDirectory())!;
          var n=_names[id]!;if(n.isEmpty||n=='..')n='file';
          var f=File('${dir.path}/$n');for(var i=1;f.existsSync();i++){f=File('${dir.path}/$i-$n');}
          final out=f.openWrite();
          try{await out.addStream(q.map((c){if(cancelled)throw 'cancelled';done+=c.length;notifyListeners();return c;}));await out.close();}
          catch(_){await out.close().catchError((_){});await f.delete();busy=false;rethrow;}
          _saved.add(n);_tokens.remove(id);if(_tokens.isEmpty){busy=false;got?.call(List.of(_saved),_from);}}}
      else if(path=='cancel'&&ip==_ip){cancelled=true;busy=false;}
      else{res.statusCode=404;}
    }catch(_){res.statusCode=500;}
    await res.close().catchError((_){});}
  Future<void> send(Peer to,List<File> files)async{
    busy=true;cancelled=false;paused=false;done=0;total=files.fold(0,(s,f)=>s+f.lengthSync());
    final c=HttpClient();
    try{
      final meta={for(var i=0;i<files.length;i++)'$i':{'id':'$i','fileName':files[i].uri.pathSegments.last,'size':files[i].lengthSync(),'fileType':'application/octet-stream'}};
      final r=jsonDecode(await _post(to.ip,to.port,'prepare-upload',{'info':info(false),'files':meta}));
      if(cancelled)throw 'Cancelled';began?.call(to.name,false);
      for(var i=0;i<files.length;i++){
        final token=r['files']['$i'];if(token==null)continue;
        final q=await c.postUrl(Uri(scheme:'http',host:to.ip,port:to.port,path:'/api/localsend/v2/upload',queryParameters:{'sessionId':'${r['sessionId']}','fileId':'$i','token':'$token'}));
        q.contentLength=files[i].lengthSync();
        await q.addStream(files[i].openRead().asyncMap((b)async{while(paused&&!cancelled){await Future.delayed(const Duration(milliseconds:100));}if(cancelled)throw 'Cancelled';done+=b.length;notifyListeners();return b;}));
        final res=await q.close();await res.drain();if(res.statusCode!=200)throw 'Failed (${res.statusCode})';}
    }finally{c.close(force:true);busy=false;}}
}
