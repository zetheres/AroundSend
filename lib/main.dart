import 'dart:io';import 'dart:math';import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';import 'package:file_picker/file_picker.dart';import 'package:shared_preferences/shared_preferences.dart';
import 'net.dart';import 'secure.dart';import 'package:flutter/foundation.dart';import 'ui.dart';import 'package:qr_flutter/qr_flutter.dart';import 'package:flutter/services.dart';import 'package:path_provider/path_provider.dart';
const themes={'Matte':[0xff121212,0xff1c1c1c,0xff2e2e2e,0xffececea,0xff969592],'Light':[0xfff6f5f2,0xffffffff,0xffdddbd5,0xff1b1a18,0xff66635d],'Dark':[0xff000000,0xff141414,0xff282828,0xffececea,0xff969592]};
const colors={'Amber':0xffdca55a,'Emerald':0xff2fc98f,'Ruby':0xffef5570,'Amethyst':0xffb57cf0};
final net=Net();late SharedPreferences sp;final nav=GlobalKey<NavigatorState>();final look=ValueNotifier(0);
bool flag(String k,[bool d=false])=>sp.getBool(k)??d;
Color tc(int i)=>Color(themes[sp.getString('Theme')??'Matte']![i]);
Color get ac=>Color(colors[sp.getString('Color')??'Amber']!);
String size(int b)=>b>1e9?'${(b/1e9).toStringAsFixed(2)} GB':'${(b/1e6).toStringAsFixed(1)} MB';
Future<void> main()async{WidgetsFlutterBinding.ensureInitialized();sp=await SharedPreferences.getInstance();net.alias=sp.getString('name')??net.alias;net.pin=sp.getString('pin')??'';net.secure=sp.getBool('Encryption')??true;
  if(sp.getStringList('cert')==null){await sp.setStringList('cert',await compute(makeCert,0));}
  final k=sp.getStringList('cert')!;net.cert=k[0];net.certKey=k[1];runApp(const App());}
class App extends StatelessWidget{const App({super.key});
  @override Widget build(c)=>ValueListenableBuilder(valueListenable:look,builder:(c,_,__)=>MaterialApp(navigatorKey:nav,debugShowCheckedModeBanner:false,
    theme:ThemeData(fontFamily:'Figtree',colorScheme:ColorScheme.fromSeed(seedColor:ac,brightness:sp.getString('Theme')=='Light'?Brightness.light:Brightness.dark).copyWith(primary:ac,onPrimary:const Color(0xff171208),surface:tc(0),onSurface:tc(3))),home:const Home()));}
class Home extends StatefulWidget{const Home({super.key});@override State<Home> createState()=>_Home();}
class _Home extends State<Home>{
  int tab=0;final files=<File>[];
  @override void initState(){super.initState();net.ask=offer;net.began=transfer;
    net.got=(n,w)=>log(n,w);
    net.start().catchError((e)=>say('$e'));}
  void log(List<String> n,String w){if(flag('Save to history',true)){sp.setStringList('hist',[for(final x in n)'$x\n$w',...?sp.getStringList('hist')]);}if(mounted)setState((){});}
  void say(String t)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t)));
  Future<T?> sheet<T>(Widget w){final x=nav.currentContext!;final phone=MediaQuery.sizeOf(x).width<640;
    return showGeneralDialog<T>(context:x,barrierColor:const Color(0xc4000000),transitionDuration:const Duration(milliseconds:200),
      transitionBuilder:(_,a,__,ch)=>FadeTransition(opacity:a,child:SlideTransition(position:Tween(begin:const Offset(0,.03),end:Offset.zero).animate(a),child:ch)),
      pageBuilder:(_,__,___)=>Align(alignment:phone?Alignment.bottomCenter:Alignment.center,child:Material(color:tc(0),shape:RoundedRectangleBorder(side:BorderSide(color:tc(2)),borderRadius:phone?const BorderRadius.vertical(top:Radius.circular(20)):BorderRadius.circular(14)),
        child:Container(width:phone?double.infinity:340,padding:const EdgeInsets.all(22),child:w))));}
  Future<bool> offer(String from,int n,int bytes)async{if(flag('Quick save')||(flag('Quick save for favorites',true)&&favs.any((f)=>f==from)))return true;
    return await sheet<bool>(Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.smartphone,size:40,color:ac),Text(from,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w600)),Text('$n files incoming, ${size(bytes)}',style:TextStyle(color:tc(4))),if(net.secure)Padding(padding:const EdgeInsets.only(top:10),child:Text('Verify: ${verifyCode(net.id,net.fromFp)}',textAlign:TextAlign.center)),const SizedBox(height:16),
      Row(children:[Expanded(child:TextButton(onPressed:()=>nav.currentState!.pop(false),child:const Text('Decline'))),Expanded(child:FilledButton(onPressed:()=>nav.currentState!.pop(true),child:const Text('Accept')))])]))==true;}
  void transfer(String who,bool inc){sheet(Transfer(who,inc));}
  Future<void> pick()async{final r=await FilePicker.platform.pickFiles(allowMultiple:true);if(r!=null)setState(()=>files.addAll(r.paths.whereType<String>().map(File.new)));}
  List<String> get favs=>sp.getStringList('fav')??[];
  void fav(String n){final f=favs;f.contains(n)?f.remove(n):f.add(n);sp.setStringList('fav',f);setState((){});}
  Future<void> addText(String t)async{if(t.isEmpty)return;final d=await getTemporaryDirectory();final f=File('${d.path}/text-${DateTime.now().millisecondsSinceEpoch}.txt');await f.writeAsString(t);setState(()=>files.add(f));}
  Future<String?> input(String head,String hint){var v='';return sheet<String>(Column(mainAxisSize:MainAxisSize.min,children:[Text(head),TextField(autofocus:true,decoration:InputDecoration(hintText:hint),onChanged:(x)=>v=x),const SizedBox(height:12),
    Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>nav.currentState!.pop(),child:const Text('Cancel')),FilledButton(onPressed:()=>nav.currentState!.pop(v.trim()),child:const Text('OK'))])]));}
  Future<void> folder()async{try{final d=await FilePicker.platform.getDirectoryPath();if(d!=null)setState(()=>files.addAll(Directory(d).listSync(recursive:true,followLinks:false).whereType<File>()));}catch(e){say('$e');}}
  void info(String head,String body){sheet(Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[title(head),Text(body,style:const TextStyle(height:1.6)),Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>nav.currentState!.pop(),child:const Text('Close')))]));}
  Widget type(IconData i,String t,VoidCallback f)=>Material(color:tc(0),child:InkWell(onTap:f,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(i,color:ac),const SizedBox(height:6),Text(t,style:const TextStyle(fontSize:12.5))])));
  Future<void> many()async{final sel=net.peers.values.toList();if(files.isEmpty||sel.isEmpty)return say('Select something and find a device first.');
    final list=List.of(files);final bad=<String>[];for(final p in sel){try{await net.send(p,list);log([for(final f in list)f.uri.pathSegments.last],p.name);}catch(e){bad.add(p.name);}}
    if(bad.isEmpty){setState(files.clear);}say(bad.isEmpty?'Sent to all devices':'Failed: ${bad.join(', ')}');}
  Future<void> send(Peer p)async{if(files.isEmpty)return say('Select something first.');if(net.busy)return say('A transfer is running.');
    try{final list=List.of(files);try{await net.send(p,list);}catch(e){if('$e'!='PIN')rethrow;final pin=await input('Enter PIN','PIN shown on the other device');if(pin==null)return;await net.send(p,list,pin);}log([for(final f in list)f.uri.pathSegments.last],p.name);setState(files.clear);say('Transfer complete');}catch(e){say('$e');}}
  Widget line(Widget w)=>Container(decoration:BoxDecoration(border:Border(top:BorderSide(color:tc(2)))),child:w);
  Widget title(String t)=>Padding(padding:const EdgeInsets.only(bottom:14),child:Text(t,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w600)));
  Future<String> url(String kind)async{final l=await NetworkInterface.list(type:InternetAddressType.IPv4);final all=l.expand((i)=>i.addresses).map((x)=>x.address);
    final ip=all.firstWhere((x)=>x.startsWith('192.168.'),orElse:()=>all.isEmpty?'0.0.0.0':all.first);return '${net.secure?'https':'http'}://$ip:$port/$kind/${net.key}';}
  Future<void> link(String kind)async{if(net.server==null)return say('Server is stopped.');if(kind=='s'&&files.isEmpty)return say('Select something first.');
    net.shared=kind=='s'?List.of(files):[];net.open=kind;final u=await url(kind);
    await sheet(Column(mainAxisSize:MainAxisSize.min,children:[title(kind=='s'?'Share via link':'Receive via link'),Container(color:Colors.white,padding:const EdgeInsets.all(8),child:SizedBox(width:180,height:180,child:QrImageView(data:u))),const SizedBox(height:10),SelectableText(u),
      Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:u)),child:const Text('Copy')),TextButton(onPressed:()=>nav.currentState!.pop(),child:const Text('Close'))])]));
    net.open='';}
  List<Widget> receive(bool phone)=>[
    if(phone)Padding(padding:const EdgeInsets.only(bottom:22),child:Row(children:[logo(),const SizedBox(width:9),const Text('AroundSend',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800))])),
    Row(children:[Container(width:8,height:8,decoration:BoxDecoration(shape:BoxShape.circle,color:net.server!=null?const Color(0xff4fd6a8):const Color(0xff777777))),const SizedBox(width:8),Text(net.server!=null?'Ready to receive':'Server stopped',style:TextStyle(color:tc(4)))]),
    Padding(padding:const EdgeInsets.only(top:10,bottom:4),child:Text(net.alias,style:TextStyle(fontSize:phone?36:44,height:1.08,fontWeight:FontWeight.w800,letterSpacing:-.8))),
    Text('#${net.fp.hashCode%900+100}',style:TextStyle(color:tc(4))),
    Align(alignment:Alignment.centerLeft,child:Flight(phone,net.server!=null)),
    MenuRow('globe','Receive via link',()=>link('r')),
    MenuRow('History','History',()=>setState(()=>tab=2)),
    MenuRow('info','Device info',()async{final u=await url('r');info('Device info','Name: ${net.alias}\nAddress: ${Uri.parse(u).host}\nPort: $port');})];
  List<Widget> sending()=>[
    title('Selection'),Text('${files.length} item, ${size(files.fold(0,(s,f)=>s+f.lengthSync()))}',style:TextStyle(color:tc(4))),
    Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Container(clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:tc(2),border:Border.all(color:tc(2)),borderRadius:BorderRadius.circular(12)),child:GridView.count(crossAxisCount:MediaQuery.sizeOf(context).width<640?3:4,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),mainAxisSpacing:1,crossAxisSpacing:1,childAspectRatio:1.5,children:[type(Icons.insert_drive_file_outlined,'File',pick),
      if(!Platform.isAndroid)type(Icons.folder_outlined,'Folder',folder),
      type(Icons.notes,'Text',()async{await addText(await input('Text','Write a message')??'');}),
      type(Icons.content_paste,'Paste',()async{await addText((await Clipboard.getData('text/plain'))?.text??'');}),
      type(Icons.photo_library_outlined,'Media',()async{final r=await FilePicker.platform.pickFiles(type:FileType.media,allowMultiple:true);if(r!=null)setState(()=>files.addAll(r.paths.whereType<String>().map(File.new)));})]))),
    for(final f in files)line(ListTile(title:Text(f.uri.pathSegments.last),trailing:IconButton(icon:const Icon(Icons.close),onPressed:()=>setState(()=>files.remove(f))))),
    Row(children:[const Expanded(child:Text('Nearby devices',style:TextStyle(fontWeight:FontWeight.w600))),IconButton(tooltip:'Scan again',icon:const Icon(Icons.refresh),onPressed:net.announce),
      IconButton(tooltip:'Send to IP address',icon:const Icon(Icons.gps_fixed),onPressed:()async{final ip=await input('Send to IP address','192.168.0.20');if(ip!=null&&ip.isNotEmpty){try{await net.probe(ip);}catch(_){say('No device found');}}}),
      IconButton(tooltip:'Send to multiple devices',icon:const Icon(Icons.groups_outlined),onPressed:many),IconButton(tooltip:'Share via link',icon:const Icon(Icons.link),onPressed:()=>link('s'))]),
    if(net.peers.isEmpty)Text('No devices found yet.',style:TextStyle(color:tc(4))),
    for(final p in net.peers.values)line(ListTile(leading:Icon(p.mobile?Icons.smartphone:Icons.computer,color:ac),title:Text(p.name),subtitle:Text('${p.os}  #${p.ip.split('.').last}'),onTap:()=>info('Device Details','Name: ${p.name}\nDevice: ${p.os}\nAddress: ${p.ip}:${p.port}\nProtocol: ${p.proto.toUpperCase()}${net.secure&&p.proto=='https'?'\n\nVerify code (compare on both screens)\n${verifyCode(net.id,p.fp)}':''}'),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(tooltip:'Favorite',icon:Icon(favs.contains(p.name)?Icons.favorite:Icons.favorite_border,color:ac),onPressed:()=>fav(p.name)),FilledButton(onPressed:()=>send(p),child:const Text('Send'))])))];
  List<Widget> history(){final h=sp.getStringList('hist')??[];return[title('History'),
    for(final x in h)line(ListTile(title:Text(x.split('\n').first),subtitle:Text(x.split('\n').last))),
    if(h.isEmpty)const Text('No transfers yet.')else TextButton(onPressed:(){sp.remove('hist');setState((){});},child:const Text('Clear all'))];}
  Widget toggle(String k,bool v,void Function(bool) f)=>line(SwitchListTile(title:Text(k),value:v,onChanged:f));
  Widget choice(String k,Iterable<String> o,String d)=>line(ListTile(title:Text(k),trailing:DropdownButton<String>(value:sp.getString(k)??d,items:[for(final x in o)DropdownMenuItem(value:x,child:Text(x))],onChanged:(v){sp.setString(k,v!);look.value++;setState((){});})));
  List<Widget> settings()=>[title('Settings'),choice('Theme',themes.keys,'Matte'),choice('Color',colors.keys,'Amber'),
    line(ListTile(title:const Text('Device name'),trailing:SizedBox(width:150,child:TextFormField(initialValue:net.alias,onFieldSubmitted:(v){if(v.trim().isEmpty)return;net.alias=v.trim();sp.setString('name',net.alias);net.announce();setState((){});})))),
    for(final k in ['Quick save','Quick save for favorites','Auto finish','Save to history'])toggle(k,flag(k,k!='Quick save'),(v){sp.setBool(k,v);setState((){});}),
    line(ListTile(title:const Text('Require PIN'),subtitle:Text(net.pin.isEmpty?'Off':'On'),onTap:()async{final v=await input('Set PIN (empty = off)','1234');if(v!=null){net.pin=v;sp.setString('pin',v);setState((){});}})),
    toggle('Encryption',net.secure,(v)async{await net.stop();net.secure=v;await sp.setBool('Encryption',v);await net.start();net.peers.clear();setState((){});}),
    toggle('Server',net.server!=null,(v)async{v?await net.start():await net.stop();setState((){});}),
    line(ListTile(title:const Text('AroundSend 1.2.0'),trailing:FilledButton(onPressed:update,child:const Text('Check update')))),
    Padding(padding:const EdgeInsets.only(top:14),child:Wrap(spacing:8,children:[
      OutlinedButton(onPressed:()=>info('How to use','1. Connect both devices to the same Wi-Fi or hotspot.\n2. Open the app on both.\n3. Choose files in Send, then pick a device.\n4. Tap Accept on the other device.\n5. Device missing? Allow port 53317 and turn off VPN.'),child:const Text('Guide')),
      OutlinedButton(onPressed:()=>info('About AroundSend','Sends files between nearby devices over your local network.\nDeveloper: Zetheres Maverick'),child:const Text('About')),
      OutlinedButton(onPressed:()=>info('Privacy','Files go directly between your devices. Transfers use HTTPS when Encryption is on for both devices. Check update contacts GitHub.'),child:const Text('Privacy'))]))];
  Future<void> update()async{final c=HttpClient();try{final q=await c.getUrl(Uri.parse('https://api.github.com/repos/zetheres/AroundSend/releases/latest'));q.headers.set('user-agent','AroundSend');final r=await q.close();final t=await r.transform(const SystemEncoding().decoder).join();
      final v=RegExp(r'"tag_name"\s*:\s*"v?([^"]+)"').firstMatch(t)?.group(1);say(v==null?'Could not check for updates.':v=='1.2.0'?'You are up to date.':'Update $v available on GitHub.');}catch(_){say('Could not check for updates.');}finally{c.close();}}
  @override Widget build(c)=>ListenableBuilder(listenable:net,builder:(c,_){
    final phone=MediaQuery.sizeOf(c).width<640;const names=['Receive','Send','History','Settings'];
    final body=Align(alignment:Alignment.topCenter,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:ListView(key:ValueKey(tab),padding:EdgeInsets.fromLTRB(phone?16:32,phone?20:28,phone?16:32,20),children:[receive(phone),sending(),history(),settings()][tab])));
    return Scaffold(body:SafeArea(child:phone?body:Column(children:[Row(children:[const Padding(padding:EdgeInsets.all(16),child:Text('AroundSend',style:TextStyle(fontWeight:FontWeight.w800))),for(var i=0;i<4;i++)InkWell(onTap:()=>setState(()=>tab=i),child:Container(height:56,alignment:Alignment.center,padding:const EdgeInsets.symmetric(horizontal:12),decoration:BoxDecoration(border:Border(bottom:BorderSide(width:2,color:i==tab?ac:Colors.transparent))),child:Row(children:[ico(names[i],i==tab?ac:tc(4),16),const SizedBox(width:7),Text(names[i],style:TextStyle(fontSize:13.5,color:i==tab?tc(3):tc(4)))])))]),Divider(height:1,color:tc(2)),Expanded(child:body)])),
      bottomNavigationBar:phone?BottomTabs(tab,(i)=>setState(()=>tab=i)):null);});
}
abstract class Loop<T extends StatefulWidget> extends State<T> with SingleTickerProviderStateMixin{
  late final AnimationController a;int get ms;
  @override void initState(){super.initState();a=AnimationController(vsync:this,duration:Duration(milliseconds:ms))..repeat();}
  @override void dispose(){a.dispose();super.dispose();}}
class Transfer extends StatefulWidget{final String who;final bool inc;const Transfer(this.who,this.inc,{super.key});@override State<Transfer> createState()=>_Transfer();}
class _Transfer extends Loop<Transfer>{@override int get ms=>1800;final clock=Stopwatch()..start();
  Widget end(String n)=>SizedBox(width:68,child:Column(children:[Container(width:46,height:46,decoration:BoxDecoration(color:tc(1),borderRadius:BorderRadius.circular(12)),child:Icon(Icons.devices,color:ac)),Text(n,textAlign:TextAlign.center,style:TextStyle(fontSize:11.5,color:tc(4)))]));
  @override Widget build(c)=>ListenableBuilder(listenable:Listenable.merge([a,net]),builder:(c,_){
    final q=net.total==0?0.0:net.done/net.total,over=!net.busy;if(over&&clock.isRunning){clock.stop();a.stop();}
    if(over&&q>=1&&flag('Auto finish')){WidgetsBinding.instance.addPostFrameCallback((_){if(c.mounted&&ModalRoute.of(c)!.isCurrent)Navigator.pop(c);});}
    final s=max(clock.elapsedMilliseconds/1000,.1),speed=net.done/s;
    return Column(mainAxisSize:MainAxisSize.min,children:[Text(over?(q>=1?'Transfer complete':'Transfer stopped'):'${widget.inc?'Receive':'Send'} in progress',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w600)),const SizedBox(height:12),
      Row(children:[end('You'),Expanded(child:SizedBox(height:60,child:LayoutBuilder(builder:(c,box)=>Stack(children:[if(!over)for(var i=0;i<3;i++)(){var t=(a.value+i/3)%1;if(widget.inc)t=1-t;
        return Positioned(left:t*(box.maxWidth-17),top:24-18*sin(t*pi),child:Transform.rotate(angle:.14*sin(t*pi),child:Container(width:17,height:21,decoration:BoxDecoration(color:ac,borderRadius:BorderRadius.circular(3)))));}()])))),end(widget.who)]),
      Row(children:[Text('${(q*100).floor()}%',style:const TextStyle(fontSize:34,fontWeight:FontWeight.w800))]),
      LinearProgressIndicator(value:q,minHeight:6,backgroundColor:tc(2),borderRadius:BorderRadius.circular(6)),const SizedBox(height:12),
      Text('${size(speed.round())}/s   ${size(net.done)} / ${size(net.total)}   ${s.round()} s',style:TextStyle(color:tc(4))),const SizedBox(height:12),
      if(!over&&!widget.inc)TextButton(onPressed:()=>setState(()=>net.paused=!net.paused),child:Text(net.paused?'Resume':'Pause')),
      TextButton(onPressed:(){if(!over)net.cancelled=true;Navigator.pop(c);},child:Text(over?'Close':'Cancel'))]);});}
