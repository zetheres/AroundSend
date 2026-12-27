import 'dart:math';import 'package:flutter/material.dart';import 'package:flutter_svg/flutter_svg.dart';import 'main.dart';
const icons={'Receive':'M2 9a15 15 0 0 1 20 0M5 12.500a10 10 0 0 1 14 0M8.500 16a5 5 0 0 1 7 0M12 19.500h.01','Send':'M3 4l19 8-19 8 3-8zM6 12h8',
'History':'M3 12a9 9 0 1 0 3-6.700V8M3 3v5h5M12 8v5l3 2','Settings':'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM10.3 2h3.4l.5 2.6 1.7.7 2.2-1.5 2.4 2.4-1.5 2.2.7 1.7 2.3.5v3.4l-2.3.5-.7 1.7 1.5 2.2-2.4 2.4-2.2-1.5-1.7.7-.5 2.5h-3.4l-.5-2.5-1.7-.7-2.2 1.5-2.4-2.4 1.5-2.2-.7-1.7L2 13.7v-3.4l2.3-.5.7-1.7-1.5-2.2 2.4-2.4 2.2 1.5 1.7-.7z',
'globe':'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM3 12h18M12 3c5 5 5 13 0 18-5-5-5-13 0-18','info':'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 11v6M12 7h.01'};
String hex(Color c)=>'#${(c.value&0xffffff).toRadixString(16).padLeft(6,'0')}';
Widget ico(String n,Color c,[double s=20])=>SvgPicture.string('<svg viewBox="0 0 24 24" fill="none" stroke="${hex(c)}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="${icons[n]}"/></svg>',width:s,height:s);
Widget logo(){const k='#171208';const t='transform="translate(3.2 3.2) scale(.7)" fill="$k"';return SvgPicture.string('<svg viewBox="0 0 40 40"><rect width="40" height="40" rx="11" fill="${hex(ac)}"/><path $t d="M24 3a21 21 0 1 0 21 21h-7A14 14 0 1 1 24 10z"/><path $t d="M18 15h9l6 6v13H18z"/><circle cx="38" cy="10" r="6.5" $t/></svg>',width:28,height:28);}
class BottomTabs extends StatelessWidget{final int tab;final ValueChanged<int> go;const BottomTabs(this.tab,this.go,{super.key});
  @override Widget build(c){const n=['Receive','Send','History','Settings'];
    return Container(decoration:BoxDecoration(color:tc(0),border:Border(top:BorderSide(color:tc(2)))),child:SafeArea(top:false,child:SizedBox(height:66,child:Row(children:[
      for(var i=0;i<4;i++)Expanded(child:InkWell(onTap:()=>go(i),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
        AnimatedContainer(duration:const Duration(milliseconds:150),width:46,height:28,alignment:Alignment.center,decoration:BoxDecoration(color:i==tab?ac.withOpacity(.18):Colors.transparent,borderRadius:BorderRadius.circular(20)),child:ico(n[i],i==tab?tc(3):tc(4))),
        const SizedBox(height:3),Text(n[i],style:TextStyle(fontSize:11.5,fontWeight:i==tab?FontWeight.w600:FontWeight.w400,color:i==tab?tc(3):tc(4)))])))]))));}}
class MenuRow extends StatelessWidget{final String icon,label;final VoidCallback tap;const MenuRow(this.icon,this.label,this.tap,{super.key});
  @override Widget build(c)=>InkWell(onTap:tap,child:Container(padding:const EdgeInsets.symmetric(vertical:17,horizontal:2),decoration:BoxDecoration(border:Border(top:BorderSide(color:tc(2)))),child:Row(children:[ico(icon,ac),const SizedBox(width:14),Text(label,style:const TextStyle(fontSize:15))])));}
class Flight extends StatefulWidget{final bool phone,live;const Flight(this.phone,this.live,{super.key});@override State<Flight> createState()=>_Flight();}
class _Flight extends Loop<Flight>{@override int get ms=>2600;
  @override Widget build(c)=>Padding(padding:const EdgeInsets.only(top:16,bottom:24),child:FittedBox(fit:BoxFit.scaleDown,child:AnimatedBuilder(animation:a,builder:(c,_)=>CustomPaint(size:Size(widget.phone?320:440,96),painter:_Paint(a.value,widget.phone,widget.live)))));}
class _Paint extends CustomPainter{final double t;final bool phone,live;_Paint(this.t,this.phone,this.live);
  @override void paint(Canvas c,Size s){
    final p=Path()..moveTo(14,26);phone?p.cubicTo(90,-14,170,118,284,60):p.cubicTo(130,-14,230,118,404,60);
    final m=p.computeMetrics().first;final dash=Paint()..style=PaintingStyle.stroke..strokeWidth=2..color=tc(2);
    for(var d=(t*60)%12-12;d<m.length;d+=12){c.drawPath(m.extractPath(max(0.0,d),max(0.0,d+5)),dash);}
    if(!live)return;
    final e=Curves.easeInOut.transform(t),at=m.getTangentForOffset(m.length*.96*min(1.0,e/.92))!;
    final o=(e<.12?e/.12:e>.82?max(0.0,(.92-e)/.10):1.0).clamp(0.0,1.0);
    c.save();c.translate(at.position.dx,at.position.dy);c.rotate(-at.angle);c.scale(1.25);
    c.drawPath(Path()..moveTo(-10,-8)..lineTo(10,0)..lineTo(-10,8)..lineTo(-6,0)..close(),Paint()..color=ac.withOpacity(o));c.restore();
    final k=t<.8?0.0:t<.9?(t-.8)*12.5:t<.97?1.25-(t-.9)/.07*.25:1-(t-.97)/.03;
    c.save();c.translate(s.width-21,59);c.scale(max(0.0,k));c.translate(-15,-19);
    c.clipPath(Path()..lineTo(19,0)..lineTo(30,11)..lineTo(30,38)..lineTo(0,38)..close());
    c.drawRRect(RRect.fromLTRBR(0,0,30,38,const Radius.circular(4)),Paint()..color=ac);
    final ink=Paint()..color=const Color(0x77000000);c.drawRect(const Rect.fromLTWH(7,18,16,3),ink);c.drawRect(const Rect.fromLTWH(7,26,12,3),ink);c.restore();}
  @override bool shouldRepaint(_)=>true;}
