import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
const url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://pidyifdlfnioqcgwunsw.supabase.co');
const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY', defaultValue: 'sb_publishable_hGUR02GRRB_K-LZw5WGybw__KxFmbWq');
const ready = url != '' && publishableKey != '';
Future<void> main() async {
 WidgetsFlutterBinding.ensureInitialized();
 if (ready) await Supabase.initialize(url: url, publishableKey: publishableKey);
 runApp(const VeyraApp());
}
class VeyraApp extends StatelessWidget {
 const VeyraApp({super.key});
 @override Widget build(BuildContext context) => MaterialApp(
  title:'Veyra', debugShowCheckedModeBanner:false,
  theme:ThemeData(brightness:Brightness.dark,scaffoldBackgroundColor:const Color(0xff090b10),colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xffa99aff),brightness:Brightness.dark),useMaterial3:true),
  home:const HomePage());
}
class HomePage extends StatefulWidget {
 const HomePage({super.key});
 @override State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage> {
 final code=TextEditingController(); final call=CallService();
 String status='Готов к звонку'; String? room; bool busy=false;
 String newCode(){const chars='ABCDEFGHJKLMNPQRSTUVWXYZ23456789';final r=Random.secure();return List.generate(6,(_)=>chars[r.nextInt(chars.length)]).join();}
 Future<void> join([String? value]) async {
  if(!ready){setState(()=>status='Добавь ключи Supabase в GitHub Secrets');return;}
  final id=(value??newCode()).trim().toUpperCase(); if(id.isEmpty)return;
  setState((){busy=true;status='Запрашиваем камеру и микрофон…';});
  try {await call.join(id,(s){if(mounted)setState(()=>status=s);});if(mounted)setState(() { room = id; busy = false; });}
  catch(e){if(mounted)setState(() { busy = false; status = 'Ошибка: $e'; });}
 }
 Future<void> leave() async {await call.leave();if(mounted)setState(() { room = null; status = 'Звонок завершён'; });}
 @override void dispose(){code.dispose();call.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  if(room!=null)return CallPage(room:room!,call:call,onLeave:leave);
  return Scaffold(body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Icon(Icons.blur_on_rounded,size:66,color:Color(0xffb7a9ff)),const SizedBox(height:16),
   const Text('veyra',textAlign:TextAlign.center,style:TextStyle(fontSize:44,fontWeight:FontWeight.w700,letterSpacing:2)),
   const SizedBox(height:8),Text('Звонки без лишнего',textAlign:TextAlign.center,style:TextStyle(color:Colors.white.withOpacity(.55))),
   const SizedBox(height:44),
   FilledButton.icon(onPressed:busy?null:()=>join(),icon:const Icon(Icons.video_call),label:const Padding(padding:EdgeInsets.all(16),child:Text('Создать видеокомнату'))),
   const SizedBox(height:22),TextField(controller:code,textCapitalization:TextCapitalization.characters,decoration:const InputDecoration(labelText:'Код комнаты',hintText:'Например A7K9Q2',prefixIcon:Icon(Icons.meeting_room_outlined),border:OutlineInputBorder())),
   const SizedBox(height:12),OutlinedButton(onPressed:busy?null:()=>join(code.text),child:const Padding(padding:EdgeInsets.all(14),child:Text('Присоединиться'))),
   const SizedBox(height:22),Text(status,textAlign:TextAlign.center,style:TextStyle(color:Colors.white.withOpacity(.6))),
   if(!ready)const Padding(padding:EdgeInsets.only(top:18),child:Text('Нужны SUPABASE_URL и SUPABASE_ANON_KEY в GitHub Settings → Secrets and variables → Actions. Не используй service_role key.',textAlign:TextAlign.center,style:TextStyle(color:Color(0xffffc979),fontSize:12,height:1.5))),
  ]))))));
 }
}
class CallService {
 final id=List.generate(20,(_)=>Random.secure().nextInt(16).toRadixString(16)).join();
 final local=RTCVideoRenderer(); final remotes=<String,RTCVideoRenderer>{}; final peers=<String,RTCPeerConnection>{};
 final iceQueue=<String,List<RTCIceCandidate>>{}; final seen=<String>{};
 MediaStream? stream; RealtimeChannel? channel; void Function(String)? status; void Function()? changed;
 bool muted=false,cameraOff=false,joined=false; String room='';
 void _setStatus(String value){status?.call(value);changed?.call();}
 Future<void> join(String roomId,void Function(String) onStatus) async {
  room=roomId;status=onStatus;await local.initialize();
  stream=await navigator.mediaDevices.getUserMedia({'audio':true,'video':{'facingMode':'user','width':1280,'height':720,'frameRate':24}});
  local.srcObject=stream;
  channel=Supabase.instance.client.channel('veyra-room-$room', opts: const RealtimeChannelConfig(private: false));
  channel!.onBroadcast(event:'signal',callback:(payload){final data=payload['payload'];if(data is Map){_signal(Map<String,dynamic>.from(data));}else{_signal(Map<String,dynamic>.from(payload));}}).subscribe((state,error){
   if(state==RealtimeSubscribeStatus.subscribed){joined=true;_setStatus('Комната $room • ожидаем участников');_send({'type':'ready','from':id});}
   else if(error!=null){_setStatus('Ошибка Realtime: $error');}
  });
 }
 Future<void> _send(Map<String,dynamic> data)async{if(channel!=null)await channel!.sendBroadcastMessage(event:'signal',payload:data);}
 Future<RTCPeerConnection> _getPeer(String other)async{
  if(peers.containsKey(other))return peers[other]!;
  final pc=await createPeerConnection({'iceServers':[{'urls':'stun:stun.l.google.com:19302'},{'urls':'stun:stun1.l.google.com:19302'}],'sdpSemantics':'unified-plan'});
  peers[other]=pc;iceQueue[other]=[];
  for(final track in stream!.getTracks()){await pc.addTrack(track,stream!);}
  pc.onIceCandidate=(c){if(c.candidate!=null)_send({'type':'ice','from':id,'to':other,'candidate':c.candidate,'mid':c.sdpMid,'line':c.sdpMLineIndex});};
  pc.onTrack=(event)async{
   if(event.streams.isEmpty)return;
   final renderer=remotes.putIfAbsent(other,()=>RTCVideoRenderer());
   if(renderer.textureId==null)await renderer.initialize();
   renderer.srcObject=event.streams.first;_setStatus('В комнате: '+(remotes.length+1).toString()+' участника');
  };
  pc.onConnectionState=(s){if(s==RTCPeerConnectionState.RTCPeerConnectionStateConnected)_setStatus('Соединение установлено');};
  return pc;
 }
 Future<void> _signal(Map<String,dynamic> m)async{
  final other=m['from']?.toString()??'';if(other.isEmpty||other==id||(m['to']!=null&&m['to']!=id))return;
  switch(m['type']){
   case 'ready': if(seen.add(other))await _send({'type':'ready','from':id,'to':other});if(id.compareTo(other)<0)await _offer(other);break;
   case 'offer':
    final pc=await _getPeer(other);await pc.setRemoteDescription(RTCSessionDescription(m['sdp'],'offer'));await _flush(other,pc);
    final answer=await pc.createAnswer();await pc.setLocalDescription(answer);await _send({'type':'answer','from':id,'to':other,'sdp':answer.sdp});break;
   case 'answer':
    final pc=peers[other];if(pc!=null){await pc.setRemoteDescription(RTCSessionDescription(m['sdp'],'answer'));await _flush(other,pc);}break;
   case 'ice':
    final c=RTCIceCandidate(m['candidate'],m['mid'],m['line']);final pc=peers[other];
    if(pc==null||await pc.getRemoteDescription()==null){iceQueue.putIfAbsent(other,()=>[]).add(c);}else{await pc.addCandidate(c);}break;
   case 'leave':await _drop(other);break;
  }
 }
 Future<void> _flush(String other,RTCPeerConnection pc)async{for(final c in iceQueue[other]??<RTCIceCandidate>[]){await pc.addCandidate(c);}iceQueue[other]?.clear();}
 Future<void> _offer(String other)async{final pc=await _getPeer(other);final offer=await pc.createOffer();await pc.setLocalDescription(offer);await _send({'type':'offer','from':id,'to':other,'sdp':offer.sdp});}
 Future<void> _drop(String other)async{await peers.remove(other)?.close();final r=remotes.remove(other);r?.srcObject=null;await r?.dispose();iceQueue.remove(other);seen.remove(other);}
 void toggleMute(){muted=!muted;for(final t in stream?.getAudioTracks()??[]){t.enabled=!muted;}}
 void toggleCamera(){cameraOff=!cameraOff;for(final t in stream?.getVideoTracks()??[]){t.enabled=!cameraOff;}}
 Future<void> switchCamera()async{final tracks=stream?.getVideoTracks()??[];if(tracks.isNotEmpty)await Helper.switchCamera(tracks.first);}
 Future<void> leave()async{
  if(joined)await _send({'type':'leave','from':id});joined=false;await channel?.unsubscribe();channel=null;
  for(final p in peers.values){await p.close();}peers.clear();
  for(final r in remotes.values){r.srcObject=null;await r.dispose();}remotes.clear();
  for(final t in stream?.getTracks()??[]){await t.stop();}await stream?.dispose();stream=null;
  local.srcObject=null;await local.dispose();iceQueue.clear();seen.clear();
 }
 Future<void> dispose()async{if(joined||stream!=null)await leave();}
}
class CallPage extends StatefulWidget{
 final String room;final CallService call;final Future<void> Function() onLeave;
 const CallPage({super.key,required this.room,required this.call,required this.onLeave});
 @override State<CallPage> createState()=>_CallPageState();
}
class _CallPageState extends State<CallPage>{
 @override void initState(){super.initState();widget.call.changed=(){if(mounted)setState((){});};}
 @override void dispose(){widget.call.changed=null;super.dispose();}
 @override Widget build(BuildContext context){
  final c=widget.call;final videos=[c.local,...c.remotes.values];
  return Scaffold(appBar:AppBar(title:Text('Комната '+widget.room),centerTitle:true),body:Column(children:[
   Expanded(child:GridView.count(padding:const EdgeInsets.all(12),crossAxisCount:videos.length==1?1:2,mainAxisSpacing:10,crossAxisSpacing:10,children:[
    _Tile(renderer:c.local,label:'Вы',mirror:true),...c.remotes.values.map((r)=>_Tile(renderer:r,label:'Участник'))
   ])),
   Container(padding:const EdgeInsets.fromLTRB(12,14,12,24),decoration:const BoxDecoration(color:Color(0xff141923)),child:Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
    _Action(icon:c.muted?Icons.mic_off:Icons.mic,label:'Микрофон',onTap:()=>setState(c.toggleMute)),
    _Action(icon:c.cameraOff?Icons.videocam_off:Icons.videocam,label:'Камера',onTap:()=>setState(c.toggleCamera)),
    _Action(icon:Icons.cameraswitch_outlined,label:'Сменить',onTap:c.switchCamera),
    _Action(icon:Icons.call_end,label:'Выйти',danger:true,onTap:widget.onLeave),
   ]))
  ]));
 }
}
class _Tile extends StatelessWidget{
 final RTCVideoRenderer renderer;final String label;final bool mirror;
 const _Tile({required this.renderer,required this.label,this.mirror=false});
 @override Widget build(BuildContext context)=>ClipRRect(borderRadius:BorderRadius.circular(20),child:Stack(fit:StackFit.expand,children:[
  const ColoredBox(color:Color(0xff202633)),
  RTCVideoView(renderer,mirror:mirror,objectFit:RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
  Positioned(left:12,bottom:12,child:DecoratedBox(decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(20)),child:Padding(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),child:Text(label))))
 ]));
}
class _Action extends StatelessWidget{
 final IconData icon;final String label;final bool danger;final VoidCallback onTap;
 const _Action({required this.icon,required this.label,required this.onTap,this.danger=false});
 @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(16),child:Padding(padding:const EdgeInsets.all(5),child:Column(mainAxisSize:MainAxisSize.min,children:[
  Container(width:54,height:54,decoration:BoxDecoration(color:danger?const Color(0xffb83d50):const Color(0xff303746),borderRadius:BorderRadius.circular(17)),child:Icon(icon)),
  const SizedBox(height:6),Text(label,style:const TextStyle(fontSize:11,color:Colors.white70))
 ])));
}
