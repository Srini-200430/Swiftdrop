import 'package:camera/camera.dart' as cam;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'drop_zone.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:image/image.dart' as im;
import 'package:zxing2/qrcode.dart' as z;
import 'package:zxing2/zxing2.dart' as zx;
import 'package:sqlite3/sqlite3.dart' as sql;
import 'link.dart';
part 'ui.dart';

const bridge=MethodChannel('drop');
late Directory home;
late SharedPreferences prefs;
late sql.Database db;
final android=Platform.isAndroid;
Future<void> main()async{
 WidgetsFlutterBinding.ensureInitialized();
 home=await getApplicationSupportDirectory();
 prefs=await SharedPreferences.getInstance();
 db=sql.sqlite3.open(p.join(home.path,'history.db'));
 db.execute('CREATE TABLE IF NOT EXISTS log(time TEXT, item TEXT)');
 runApp(const DropApp());
}
class DropApp extends StatefulWidget{
 const DropApp({super.key});
 @override State<DropApp> createState()=>DropState();
}
class DropState extends State<DropApp> with WidgetsBindingObserver{
 String peerId='';
 Timer? idle;
 void arm(){
 idle?.cancel();
 idle=Timer(const Duration(minutes:15),(){if(busy){arm();}else if(link!=null){reset('Session expired');}});
 }
 final nav=GlobalKey<NavigatorState>();
 final ip=TextEditingController(),pin=TextEditingController();
 bool dark=prefs.getBool('dark')??true,busy=false,paused=false,pairing=false;
 String folder='',mode='home',status='',own='',code='',token='',peer='',progress='';
 double fraction=0;
 final name=Platform.localHostname;
 final nearby=<String,String>{};
 final queue=<String,File>{};
 ServerSocket? server;
 RawDatagramSocket? udp;
 Timer? beacon,expires;
 Link? link,pending;
 StreamIterator<Map>? replies;
 StreamController<Map>? channel;
 int attempts=0;
 DateTime until=DateTime.now();
 void refresh([String? msg]){if(mounted)setState((){if(msg!=null)status=msg;});}
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);guard(()async{
 folder=android?(await bridge.invokeMethod<String>('location')??''):(prefs.getString('folder')??'');
 if(!android&&!await Directory(folder).exists())folder='';
 refresh();await shares();
 });}
 @override void didChangeAppLifecycleState(AppLifecycleState s){if(s==AppLifecycleState.resumed)guard(shares);}
 Future<void> shares()async{
 if(!android)return;
 final files=await bridge.invokeListMethod<String>('share');
 if(files!=null&&files.isNotEmpty){await add(files);refresh('Shared items ready. Review before sending.');}
 }
 Future<void> guard(Future<void> Function() action)async{try{await action();}catch(e){refresh(e.toString());}}
 Future<void> choose()async{
 final path=android?await bridge.invokeMethod<String>('choose'):await FilePicker.platform.getDirectoryPath(dialogTitle:'Save received files here');
 if(path!=null){folder=path;await prefs.setString('folder',path);refresh('Folder saved');}
 }
 Future<bool> confirm(String title,String body)async=>await showDialog<bool>(context:nav.currentContext!,builder:(c)=>AlertDialog(title:Text(title),content:Text(body),actions:[
 TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Decline')),
 FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Approve'))]))??false;
 static const radio=MethodChannel('drop/radio');
 final phones=<String,String>{};
 String session='';
 bool get wireless=>session.isNotEmpty;
 Future<void> bluetooth(bool receiving,[String? address])async{
 final secret=pin.text.trim();
 if(address!=null&&!RegExp(r'^\d{4}{beacon?.cancel();expires?.cancel();udp?.close();udp=null;server?.close();server=null;nearby.clear();}
 void reset([String msg='Disconnected']){
 if(wireless){session='';phones.clear();unawaited(radio.invokeMethod<void>('stop'));}idle?.cancel();stopSearch();pending?.close();pending=null;link?.close();link=null;channel?.close();channel=null;
 mode='home';pairing=false;busy=false;paused=false;peer='';pin.clear();progress='';refresh(msg);
 }
 Future<void> start(bool receive)async{
 reset('Finding a local network…');
 final addresses=(await NetworkInterface.list(type:InternetAddressType.IPv4)).expand((v)=>v.addresses).map((a)=>a.address).where(local).toList();
 if(addresses.isEmpty){reset('Join the same Wi-Fi or hotspot, then try again.');return;}
 own=addresses.first;mode=receive?'receive':'send';
 if(receive){
 code=rng.nextInt(10000).toString().padLeft(4,'0');token=base64Url.encode(randomBytes(24));attempts=0;
 until=DateTime.now().add(const Duration(minutes:2));
 server=await ServerSocket.bind(InternetAddress.anyIPv4,port);
 server!.listen((s){
 if(pairing||link!=null||!local(s.remoteAddress.address)||attempts>=5||DateTime.now().isAfter(until)){s.destroy();return;}
 attempts++;guard(()=>pair(s,true,''));
 });
 expires=Timer(const Duration(minutes:2),(){if(link==null)reset('Code expired. Tap Receive again.');});
 }
 refresh(receive?'Waiting for a sender · expires in 2 minutes':'Choose a device or enter its address');
 final u=udp=await RawDatagramSocket.bind(InternetAddress.anyIPv4,receive?port:0);
 u.broadcastEnabled=true;
 u.listen((e){
 final d=u.receive();if(d==null||!local(d.address.address)||d.data.length>256)return;
 final msg=utf8.decode(d.data,allowMalformed:true);
 if(receive&&msg=='SWIFT6?'){u.send(utf8.encode('SWIFT6 '+name),d.address,d.port);}
 if(!receive&&msg.startsWith('SWIFT6 ')&&nearby.length<100){nearby[d.address.address]=msg.substring(7);refresh();}
 });
 if(!receive){
 void search(){for(final a in {'255.255.255.255',...addresses.map((h)=>h.substring(0,h.lastIndexOf('.')+1)+'255')}){try{u.send(utf8.encode('SWIFT6?'),InternetAddress(a),port);}catch(_){}}}
 search();beacon=Timer.periodic(const Duration(seconds:3),(_)=>search());
 }
 }
 String get qr=>'SWIFT6 '+own+' '+token;
 Future<void> connect([String? scan])async{
 if(pairing||link!=null)return;
 final a=scan?.split(' ');
 if(a!=null&&(a.length!=3||a.first!='SWIFT6'||a.last.length!=32))throw FormatException('Invalid SwiftDrop QR');
 final host=a?[1]??ip.text.trim(),secret=a?.last??pin.text.trim();
 if(!local(host)||secret.isEmpty||a==null&&!RegExp(r'^\d{4}$').hasMatch(secret))throw FormatException('Enter a private IPv4 address and four digits');
 pairing=true;refresh('Connecting…');
 try{final s=await Socket.connect(host,port,timeout:const Duration(seconds:8));if(mode!='send'){s.destroy();return;}await pair(s,false,secret);}finally{pairing=false;refresh();}
 }
 Future<void> pair(Socket s,bool receiver,String secret,[Link? transport])async{
 pairing=true;final l=pending=transport??Link(s,receiver);
 try{
 final fingerprint=await l.hello().timeout(const Duration(seconds:10));
 final seed=prefs.getString('identity')??base64Encode(randomBytes(32));
 await prefs.setString('identity',seed);
 final id=await l.authenticate(base64Decode(seed)).timeout(const Duration(seconds:12));
 final known=(prefs.getStringList('trusted')??[]).contains(id);
 await l.send({'name':name});final who=(await l.get().timeout(const Duration(seconds:10)))['name'] as String;
 if(who.length>100||who.contains(RegExp(r'[\x00-\x1f]')))throw FormatException();
 if(!await confirm('Compare • '+fingerprint,(known?'Trusted device: ':'New device: ')+who+'\n'+ (wireless?'Bluetooth':s.remoteAddress.address)+'\nOnly approve if both screens show the same eight characters.'))throw Exception('Declined');
 if(l!=pending)throw Exception('Expired');
 if(receiver){
 final proof=(await l.get().timeout(const Duration(seconds:90)))['proof'];
 if(DateTime.now().isAfter(until)||proof!=code&&proof!=token)throw Exception('Incorrect code');
 await l.send({'ok':true});
 }else{
 await l.send({'proof':secret});
 if((await l.get().timeout(const Duration(seconds:100)))['ok']!=true)throw Exception('Pairing rejected');
 }
 if(l!=pending)throw Exception('Expired');
 stopSearch();pending=null;link=l;mode='connected';peer=who;peerId=id;arm();pairing=false;
 channel=StreamController<Map>();replies=StreamIterator(channel!.stream);
 refresh(wireless?'Encrypted Bluetooth connection':'Encrypted Wi-Fi connection');unawaited(listen(l));
 }catch(e){l.close();if(l==pending){pending=null;pairing=false;if(wireless)reset('Pairing failed. Check the code and retry.');else if(receiver&&attempts>=5)reset('Attempt limit reached');else refresh('Pairing failed. Check code and address.');}}
 }
 Future<void> listen(Link l)async{
 try{while(link==l){
 final m=await l.get();if(link!=l)return;
 if(m['offer']!=null){
 if(busy){throw Exception('Both devices sending. Retry one at a time.');}
 arm();busy=true;refresh();await receive(l,m);busy=false;progress='';refresh();
 }else if(busy&&m['ack']!=null){channel!.add(m);}else{throw FormatException();}
 }}catch(e){if(l==link)reset('Connection ended. Pair again to retry. '+e.toString());}
 }
 void enqueue(String title,File file){
 final key=safe(title);
 if(queue.containsKey(key)&&queue[key]!.path!=file.path)throw Exception('Duplicate selection: '+key+'. Send these files separately.');
 queue[key]=file;
 }
 Future<void> add(Iterable<String> paths)async{
 for(final path in paths){
 if(await FileSystemEntity.isDirectory(path)){
 await for(final e in Directory(path).list(recursive:true,followLinks:false)){
 if(e is File)enqueue(p.relative(e.path,from:p.dirname(path)).replaceAll('\\','/'),e);
 }
 }else{enqueue(p.basename(path),File(path));}
 }refresh();
 }
 Future<String> digest(File f)async=>(await sha256.bind(f.openRead()).first).toString();
 void record(String text){db.execute('INSERT INTO log VALUES(?,?)',[DateTime.now().toLocal().toString().split('.').first,text]);refresh(text);}
 void meter(String title,int n,int all,int base,Stopwatch sw){
 final rate=(n-base)/max(0.001,sw.elapsedMilliseconds/1000);
 String mb(num x)=>(x/1048576).toStringAsFixed(2);
 fraction=all==0?1:n/all;progress=title+'\n'+mb(n)+' / '+mb(all)+' MiB  ·  '+mb(rate)+' MiB/s  ·  '+((all-n)/max(rate,1)).ceil().toString()+'s left';refresh();
 }
 Future<void> waitPause(Link l)async{while(paused&&link==l){await Future.delayed(const Duration(milliseconds:150));}if(link!=l)throw Exception('Cancelled');}
 Future<void> transmit()async{
 final l=link;if(busy||l==null)return;arm();busy=true;refresh();
 final stream=replies!;
 Future<int> ack()async{if(!await stream.moveNext())throw Exception('Disconnected');return stream.current['ack'] as int;}
 try{
 for(final item in queue.entries.toList()){
 final f=item.value,n=await f.length();refresh('Checking '+item.key);
 final hash=await digest(f);
 await l.send({'offer':item.key,'size':n,'hash':hash});
 int offset=await ack();if(offset<0){refresh('File declined');break;}if(offset>n)throw FormatException();
 final base=offset,sw=Stopwatch()..start(),reader=await f.open();int buffer=131072;
 try{await reader.setPosition(offset);
 while(offset<n){
 await waitPause(l);final tick=sw.elapsedMilliseconds;
 final bytes=await reader.read(min(buffer,n-offset));if(bytes.isEmpty)throw Exception('Source changed');
 await l.write(bytes);offset+=bytes.length;
 buffer=sw.elapsedMilliseconds-tick<80?min(buffer*2,1048576):max(65536,buffer~/2);
 meter(item.key,offset,n,base,sw);
 }}finally{await reader.close();}
 if(await ack()!=n)throw Exception('Verification failed');
 queue.remove(item.key);record('Sent · '+item.key);
 }
 }catch(e){if(link==l)reset('Retry after pairing · '+e.toString());}finally{if(link==l){busy=false;progress='';refresh();}}
 }
 Future<void> receive(Link l,Map m)async{
 final title=safe(m['offer'] as String),n=m['size'] as int,hash=m['hash'] as String;
 if(n<0||!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash))throw FormatException();
 if(!await confirm('Receive from '+peer+'?',title+'\n'+n.toString()+' bytes\nSave in '+folder)){await l.send({'ack':-1});return;}
 final tmp=File(p.join(home.path,hash+'.part'));
 if(await tmp.exists()&&await tmp.length()>n)await tmp.delete();
 final out=await tmp.open(mode:FileMode.append);
 try{
 int pos=await out.length();final base=pos,sw=Stopwatch()..start();
 await l.send({'ack':pos});
 while(pos<n){
 await waitPause(l);final b=await l.next();if(b.isEmpty||pos+b.length>n)throw FormatException();
 await out.writeFrom(b);pos+=b.length;meter(title,pos,n,base,sw);
 }
 await out.flush();
 }finally{await out.close();}
 if(await digest(tmp)!=hash){await tmp.delete();throw Exception('Invalid SHA-256');}
 if(android){await bridge.invokeMethod('save',{'file':tmp.path,'name':title,'hash':hash});}
 else{
 var dir=Directory(folder);final root=await dir.resolveSymbolicLinks();
 for(final part in title.split('/')..removeLast()){
 dir=Directory(p.join(dir.path,part));await dir.create();
 if(!p.isWithin(root,await dir.resolveSymbolicLinks()))throw FormatException();
 }
 final dest=File(p.join(dir.path,title.split('/').last));
 if(await FileSystemEntity.type(dest.path,followLinks:false)==FileSystemEntityType.notFound){
 await dest.create(exclusive:true);
 try{await tmp.openRead().pipe(dest.openWrite());if(await digest(dest)!=hash)throw Exception('Copy failed');}catch(e){await dest.delete();rethrow;}
 }else if(await FileSystemEntity.isLink(dest.path)||await digest(dest)!=hash){throw Exception('Name already exists');}
 }
 await tmp.delete();record('Received · '+title);await l.send({'ack':n});
 }
 @override Widget build(BuildContext context)=>render();
}
).hasMatch(secret)){refresh('Enter the four digits on the receiving phone first');return;}
 reset('Starting Bluetooth…');
 if(!await radio.invokeMethod<bool>('permission').then((v)=>v??false)){refresh('Allow Nearby devices or location to use Bluetooth');return;}
 final id=session=base64Encode(randomBytes(16));
 radio.setMethodCallHandler((call)async{
 final args=call.arguments as List;
 if(session!=args.first)return;
 final value=args.last as String;
 if(call.method=='device'){
 final parts=value.split('|');if(phones.length<100)phones[parts.first]=parts.last;refresh();
 }else if(call.method=='failure'){reset(value);}else{refresh(value);}
 });
 try{
 mode=receiving?'receive':'send';
 if(!receiving&&address==null){
 refresh('Enter the receiver code and tap its Bluetooth name. Only choose a phone running SwiftDrop.');
 await radio.invokeMethod('scan',{'session':id});return;
 }
 if(receiving){
 code=rng.nextInt(10000).toString().padLeft(4,'0');token=base64Encode(randomBytes(32));
 until=DateTime.now().add(const Duration(minutes:2));attempts=0;own='Bluetooth · 2 minutes';
 }
 final key=randomBytes(32);
 final gate=await ServerSocket.bind(InternetAddress.loopbackIPv4,0);
 if(id!=session){await gate.close();return;}
 server=gate;
 gate.listen((s)async{
 if(id!=session||pairing){s.destroy();return;}
 final candidate=Link(s,receiving);
 try{
 final auth=await candidate.read(32).timeout(const Duration(seconds:3));
 if(id!=session||pairing||base64Encode(auth)!=base64Encode(key)){s.destroy();return;}
 await gate.close();
 await pair(s,receiving,secret,candidate);
 }catch(_){s.destroy();if(id==session)reset('Bluetooth disconnected');}
 });
 expires=Timer(const Duration(minutes:2),(){if(session==id&&link==null)reset('Bluetooth pairing expired');});
 refresh(receiving?'Allow visibility and accept Android pairing':'Connecting via Bluetooth…');
 await radio.invokeMethod('open',{'session':id,'address':address,'port':gate.port,'key':key});
 }catch(e){reset(e.toString());}
 }
 void stopSearch(){beacon?.cancel();expires?.cancel();udp?.close();udp=null;server?.close();server=null;nearby.clear();}
 void reset([String msg='Disconnected']){
 idle?.cancel();stopSearch();pending?.close();pending=null;link?.close();link=null;channel?.close();channel=null;
 mode='home';pairing=false;busy=false;paused=false;peer='';pin.clear();progress='';refresh(msg);
 }
 Future<void> start(bool receive)async{
 reset('Finding a local network…');
 final addresses=(await NetworkInterface.list(type:InternetAddressType.IPv4)).expand((v)=>v.addresses).map((a)=>a.address).where(local).toList();
 if(addresses.isEmpty){reset('Join the same Wi-Fi or hotspot, then try again.');return;}
 own=addresses.first;mode=receive?'receive':'send';
 if(receive){
 code=rng.nextInt(10000).toString().padLeft(4,'0');token=base64Url.encode(randomBytes(24));attempts=0;
 until=DateTime.now().add(const Duration(minutes:2));
 server=await ServerSocket.bind(InternetAddress.anyIPv4,port);
 server!.listen((s){
 if(pairing||link!=null||!local(s.remoteAddress.address)||attempts>=5||DateTime.now().isAfter(until)){s.destroy();return;}
 attempts++;guard(()=>pair(s,true,''));
 });
 expires=Timer(const Duration(minutes:2),(){if(link==null)reset('Code expired. Tap Receive again.');});
 }
 refresh(receive?'Waiting for a sender · expires in 2 minutes':'Choose a device or enter its address');
 final u=udp=await RawDatagramSocket.bind(InternetAddress.anyIPv4,receive?port:0);
 u.broadcastEnabled=true;
 u.listen((e){
 final d=u.receive();if(d==null||!local(d.address.address)||d.data.length>256)return;
 final msg=utf8.decode(d.data,allowMalformed:true);
 if(receive&&msg=='SWIFT6?'){u.send(utf8.encode('SWIFT6 '+name),d.address,d.port);}
 if(!receive&&msg.startsWith('SWIFT6 ')&&nearby.length<100){nearby[d.address.address]=msg.substring(7);refresh();}
 });
 if(!receive){
 void search(){for(final a in {'255.255.255.255',...addresses.map((h)=>h.substring(0,h.lastIndexOf('.')+1)+'255')}){try{u.send(utf8.encode('SWIFT6?'),InternetAddress(a),port);}catch(_){}}}
 search();beacon=Timer.periodic(const Duration(seconds:3),(_)=>search());
 }
 }
 String get qr=>'SWIFT6 '+own+' '+token;
 Future<void> connect([String? scan])async{
 if(pairing||link!=null)return;
 final a=scan?.split(' ');
 if(a!=null&&(a.length!=3||a.first!='SWIFT6'||a.last.length!=32))throw FormatException('Invalid SwiftDrop QR');
 final host=a?[1]??ip.text.trim(),secret=a?.last??pin.text.trim();
 if(!local(host)||secret.isEmpty||a==null&&!RegExp(r'^\d{4}$').hasMatch(secret))throw FormatException('Enter a private IPv4 address and four digits');
 pairing=true;refresh('Connecting…');
 try{final s=await Socket.connect(host,port,timeout:const Duration(seconds:8));if(mode!='send'){s.destroy();return;}await pair(s,false,secret);}finally{pairing=false;refresh();}
 }
 Future<void> pair(Socket s,bool receiver,String secret)async{
 pairing=true;final l=pending=Link(s,receiver);
 try{
 final fingerprint=await l.hello().timeout(const Duration(seconds:10));
 final seed=prefs.getString('identity')??base64Encode(randomBytes(32));
 await prefs.setString('identity',seed);
 final id=await l.authenticate(base64Decode(seed)).timeout(const Duration(seconds:12));
 final known=(prefs.getStringList('trusted')??[]).contains(id);
 await l.send({'name':name});final who=(await l.get().timeout(const Duration(seconds:10)))['name'] as String;
 if(who.length>100||who.contains(RegExp(r'[\x00-\x1f]')))throw FormatException();
 if(!await confirm('Compare • '+fingerprint,(known?'Trusted device: ':'New device: ')+who+'\n'+s.remoteAddress.address+'\nOnly approve if both screens show the same eight characters.'))throw Exception('Declined');
 if(l!=pending)throw Exception('Expired');
 if(receiver){
 final proof=(await l.get().timeout(const Duration(seconds:90)))['proof'];
 if(DateTime.now().isAfter(until)||proof!=code&&proof!=token)throw Exception('Incorrect code');
 await l.send({'ok':true});
 }else{
 await l.send({'proof':secret});
 if((await l.get().timeout(const Duration(seconds:100)))['ok']!=true)throw Exception('Pairing rejected');
 }
 if(l!=pending)throw Exception('Expired');
 stopSearch();pending=null;link=l;mode='connected';peer=who;peerId=id;arm();pairing=false;
 channel=StreamController<Map>();replies=StreamIterator(channel!.stream);
 refresh('Encrypted connection');unawaited(listen(l));
 }catch(e){l.close();if(l==pending){pending=null;pairing=false;if(receiver&&attempts>=5)reset('Attempt limit reached');else refresh('Pairing failed. Check code and address.');}}
 }
 Future<void> listen(Link l)async{
 try{while(link==l){
 final m=await l.get();if(link!=l)return;
 if(m['offer']!=null){
 if(busy){throw Exception('Both devices sending. Retry one at a time.');}
 arm();busy=true;refresh();await receive(l,m);busy=false;progress='';refresh();
 }else if(busy&&m['ack']!=null){channel!.add(m);}else{throw FormatException();}
 }}catch(e){if(l==link)reset('Connection ended. Pair again to retry. '+e.toString());}
 }
 void enqueue(String title,File file){
 final key=safe(title);
 if(queue.containsKey(key)&&queue[key]!.path!=file.path)throw Exception('Duplicate selection: '+key+'. Send these files separately.');
 queue[key]=file;
 }
 Future<void> add(Iterable<String> paths)async{
 for(final path in paths){
 if(await FileSystemEntity.isDirectory(path)){
 await for(final e in Directory(path).list(recursive:true,followLinks:false)){
 if(e is File)enqueue(p.relative(e.path,from:p.dirname(path)).replaceAll('\\','/'),e);
 }
 }else{enqueue(p.basename(path),File(path));}
 }refresh();
 }
 Future<String> digest(File f)async=>(await sha256.bind(f.openRead()).first).toString();
 void record(String text){db.execute('INSERT INTO log VALUES(?,?)',[DateTime.now().toLocal().toString().split('.').first,text]);refresh(text);}
 void meter(String title,int n,int all,int base,Stopwatch sw){
 final rate=(n-base)/max(0.001,sw.elapsedMilliseconds/1000);
 String mb(num x)=>(x/1048576).toStringAsFixed(2);
 fraction=all==0?1:n/all;progress=title+'\n'+mb(n)+' / '+mb(all)+' MiB  ·  '+mb(rate)+' MiB/s  ·  '+((all-n)/max(rate,1)).ceil().toString()+'s left';refresh();
 }
 Future<void> waitPause(Link l)async{while(paused&&link==l){await Future.delayed(const Duration(milliseconds:150));}if(link!=l)throw Exception('Cancelled');}
 Future<void> transmit()async{
 final l=link;if(busy||l==null)return;arm();busy=true;refresh();
 final stream=replies!;
 Future<int> ack()async{if(!await stream.moveNext())throw Exception('Disconnected');return stream.current['ack'] as int;}
 try{
 for(final item in queue.entries.toList()){
 final f=item.value,n=await f.length();refresh('Checking '+item.key);
 final hash=await digest(f);
 await l.send({'offer':item.key,'size':n,'hash':hash});
 int offset=await ack();if(offset<0){refresh('File declined');break;}if(offset>n)throw FormatException();
 final base=offset,sw=Stopwatch()..start(),reader=await f.open();int buffer=131072;
 try{await reader.setPosition(offset);
 while(offset<n){
 await waitPause(l);final tick=sw.elapsedMilliseconds;
 final bytes=await reader.read(min(buffer,n-offset));if(bytes.isEmpty)throw Exception('Source changed');
 await l.write(bytes);offset+=bytes.length;
 buffer=sw.elapsedMilliseconds-tick<80?min(buffer*2,1048576):max(65536,buffer~/2);
 meter(item.key,offset,n,base,sw);
 }}finally{await reader.close();}
 if(await ack()!=n)throw Exception('Verification failed');
 queue.remove(item.key);record('Sent · '+item.key);
 }
 }catch(e){if(link==l)reset('Retry after pairing · '+e.toString());}finally{if(link==l){busy=false;progress='';refresh();}}
 }
 Future<void> receive(Link l,Map m)async{
 final title=safe(m['offer'] as String),n=m['size'] as int,hash=m['hash'] as String;
 if(n<0||!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash))throw FormatException();
 if(!await confirm('Receive from '+peer+'?',title+'\n'+n.toString()+' bytes\nSave in '+folder)){await l.send({'ack':-1});return;}
 final tmp=File(p.join(home.path,hash+'.part'));
 if(await tmp.exists()&&await tmp.length()>n)await tmp.delete();
 final out=await tmp.open(mode:FileMode.append);
 try{
 int pos=await out.length();final base=pos,sw=Stopwatch()..start();
 await l.send({'ack':pos});
 while(pos<n){
 await waitPause(l);final b=await l.next();if(b.isEmpty||pos+b.length>n)throw FormatException();
 await out.writeFrom(b);pos+=b.length;meter(title,pos,n,base,sw);
 }
 await out.flush();
 }finally{await out.close();}
 if(await digest(tmp)!=hash){await tmp.delete();throw Exception('Invalid SHA-256');}
 if(android){await bridge.invokeMethod('save',{'file':tmp.path,'name':title,'hash':hash});}
 else{
 var dir=Directory(folder);final root=await dir.resolveSymbolicLinks();
 for(final part in title.split('/')..removeLast()){
 dir=Directory(p.join(dir.path,part));await dir.create();
 if(!p.isWithin(root,await dir.resolveSymbolicLinks()))throw FormatException();
 }
 final dest=File(p.join(dir.path,title.split('/').last));
 if(await FileSystemEntity.type(dest.path,followLinks:false)==FileSystemEntityType.notFound){
 await dest.create(exclusive:true);
 try{await tmp.openRead().pipe(dest.openWrite());if(await digest(dest)!=hash)throw Exception('Copy failed');}catch(e){await dest.delete();rethrow;}
 }else if(await FileSystemEntity.isLink(dest.path)||await digest(dest)!=hash){throw Exception('Name already exists');}
 }
 await tmp.delete();record('Received · '+title);await l.send({'ack':n});
 }
 @override Widget build(BuildContext context)=>render();
}
