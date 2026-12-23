part of 'main.dart';

const mint=Color(0xff68efdd);
extension Screens on DropState{
 Future<void> scan(bool image)async{
 String? value;
 if(image){
 final pick=await FilePicker.platform.pickFiles(type:FileType.image);
 if(pick==null)return;
 value=await decodeImage(pick.files.single.path!);
 }else{
 value=await Navigator.push<String>(nav.currentContext!,MaterialPageRoute(builder:(c)=>const CameraPage()));
 }
 if(value!=null)await connect(value);
 }
 Future<void> pick(bool directory)async{
 if(directory){
 refresh('Choose a folder. Android prepares a local copy.');
 final d=android?await bridge.invokeMethod<String>('source'):await FilePicker.platform.getDirectoryPath();
 if(d!=null)await add([d]);refresh();
 }else{
 final a=await FilePicker.platform.pickFiles(allowMultiple:true);
 if(a!=null)await add(a.paths.whereType<String>());
 }
 }
 Future<void> textFile()async{
 final controller=TextEditingController();
 final t=await showDialog<String>(context:nav.currentContext!,builder:(c)=>AlertDialog(title:const Text('Send text'),content:TextField(controller:controller,maxLines:5,decoration:const InputDecoration(hintText:'Type or paste a message')),actions:[
 TextButton(onPressed:()async{controller.text=(await Clipboard.getData('text/plain'))?.text??'';},child:const Text('Paste')),
 FilledButton(onPressed:()=>Navigator.pop(c,controller.text),child:const Text('Add'))]));
 if(t==null||t.isEmpty)return;
 final file=File(p.join((await getTemporaryDirectory()).path,'Text-'+DateTime.now().millisecondsSinceEpoch.toString()+'.txt'));
 await file.writeAsString(t);await add([file.path]);
 }
 Future<void> library()async{
 final trusted=prefs.getStringList('trusted')??[];
 final entries=db.select('SELECT * FROM log ORDER BY rowid DESC LIMIT 200');
 await showModalBottomSheet(context:nav.currentContext!,showDragHandle:true,builder:(c)=>ListView(children:[
 ListTile(title:const Text('Received files'),subtitle:Text(folder),leading:const Icon(Icons.folder_open),onTap:()=>guard(()async{
 if(android){if(!await bridge.invokeMethod<bool>('open').then((v)=>v??false))refresh('Open the selected folder in Files');}
 else{await Process.start('explorer.exe',[folder]);}
 if(c.mounted)Navigator.pop(c);
 })),
 ListTile(title:const Text('Change save folder'),enabled:!busy,onTap:(){Navigator.pop(c);guard(choose);}),
 const Divider(),const ListTile(title:Text('Trusted devices')),
 if(link!=null&&!trusted.contains(peerId))ListTile(leading:const Icon(Icons.verified_user_outlined),title:Text('Remember '+peer),subtitle:Text(peerId.substring(0,16)),onTap:()async{await prefs.setStringList('trusted',[...trusted,peerId]);await prefs.setString(peerId,peer);if(c.mounted)Navigator.pop(c);}),
 for(final id in trusted)ListTile(title:Text(prefs.getString(id)??'Device'),subtitle:Text(id.substring(0,16)),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()async{trusted.remove(id);await prefs.setStringList('trusted',trusted);await prefs.remove(id);if(c.mounted)Navigator.pop(c);})),
 const Divider(),const ListTile(title:Text('Transfer history')),
 if(entries.isEmpty)const ListTile(title:Text('No completed transfers yet')),
 for(final e in entries)ListTile(title:Text(e['item']),subtitle:Text(e['time']))]));
 }
 Widget button(String label,IconData icon,Future<void> Function() fn)=>FilledButton.tonalIcon(onPressed:()=>guard(fn),icon:Icon(icon),label:Text(label));
 Widget action(bool send)=>Expanded(child:InkWell(onTap:()=>guard(()=>start(!send)),borderRadius:BorderRadius.circular(28),child:Container(height:154,decoration:BoxDecoration(borderRadius:BorderRadius.circular(28),gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:send?const [Color(0xff9961ff),Color(0xff5031cc)]:const [Color(0xff137e88),Color(0xff13505e)])),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(send?Icons.north_east:Icons.south_west,color:Colors.white,size:46),const SizedBox(height:14),Text(send?'Send':'Receive',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:21))]))));
 Widget render(){
 final theme=ThemeData(useMaterial3:true,colorSchemeSeed:const Color(0xff8357ff),brightness:dark?Brightness.dark:Brightness.light,scaffoldBackgroundColor:dark?const Color(0xff090d19):const Color(0xfff4f5ff),inputDecorationTheme:InputDecorationTheme(filled:true,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none)));
 return MaterialApp(navigatorKey:nav,theme:theme,debugShowCheckedModeBanner:false,title:'SwiftDrop',home:Scaffold(body:SafeArea(child:dropZone((files){if(!busy)guard(()=>add(files));},Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:730),child:ListView(padding:const EdgeInsets.all(22),children:[
 Row(children:[Image.asset('logo.png',width:42),const SizedBox(width:12),const Expanded(child:Text('SwiftDrop',style:TextStyle(fontSize:24,fontWeight:FontWeight.w800))),IconButton(tooltip:'Theme',icon:Icon(dark?Icons.light_mode_outlined:Icons.dark_mode_outlined),onPressed:(){dark=!dark;prefs.setBool('dark',dark);refresh();}),if(folder.isNotEmpty)IconButton(tooltip:'Library',onPressed:library,icon:const Icon(Icons.folder_open_rounded))]),
 const SizedBox(height:22),
 if(folder.isEmpty)...[
 const Text('Where should files land?',style:TextStyle(fontSize:30,fontWeight:FontWeight.bold)),const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Text('Choose or create a folder you can open in Files. You can change it later in Library.')),
 button('Choose save folder',Icons.create_new_folder_outlined,choose)
 ]else...[
 if(mode=='home')...[
 const SizedBox(height:24),const Text('Share nearby',style:TextStyle(fontSize:32,fontWeight:FontWeight.bold)),Text(name+'  ·  Offline',style:TextStyle(color:dark?mint:Colors.teal.shade800)),const SizedBox(height:24),
 if(android)FilledButton.icon(onPressed:hosting?null:()=>guard(hostWifi),icon:const Icon(Icons.wifi_tethering),label:const Text('Create offline Wi-Fi')),
 Row(children:[action(true),const SizedBox(width:14),action(false)]),
 if(android)...[const SizedBox(height:16),const Text('Or share directly between Android phones'),Wrap(spacing:8,children:[button('Bluetooth send',Icons.bluetooth_searching,()=>bluetooth(false)),button('Bluetooth receive',Icons.bluetooth_connected,()=>bluetooth(true))])],
 const SizedBox(height:18),const Text('Connect both devices to the same Wi-Fi or mobile hotspot. Internet is optional. On Windows, allow SwiftDrop on private networks.'),
 ]else Row(children:[Expanded(child:Text(mode=='connected'?'Connected · '+peer:mode=='receive'?'Receive on '+name:'Find nearby devices',style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold))),IconButton(tooltip:'Disconnect',onPressed:()=>reset(),icon:const Icon(Icons.close))]),
 if(mode=='receive')...[
 if(hotspot!=null)SelectableText('Join Wi-Fi: '+hotspot!.first+'\nPassword: '+hotspot!.last+'\nThen scan this pairing QR in SwiftDrop.'),
 if(wireless)const Icon(Icons.bluetooth_connected,size:108) else Center(child:Container(padding:const EdgeInsets.all(18),margin:const EdgeInsets.all(22),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(26),boxShadow:const [BoxShadow(color:Color(0x5668efdd),blurRadius:40)]),child:QrImageView(data:qr,size:190))),
 Text(code,textAlign:TextAlign.center,style:const TextStyle(fontSize:44,letterSpacing:12,fontWeight:FontWeight.bold)),Text(own,textAlign:TextAlign.center)],
 if(mode=='send'&&wireless)...[
 const Radar(),TextField(controller:pin,inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(4)],keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Receiver code')),
 for(final item in phones.entries)ListTile(leading:const Icon(Icons.bluetooth),title:Text(item.value),subtitle:Text(item.key),onTap:()=>guard(()=>bluetooth(false,item.key))),
 button('Scan again',Icons.refresh,()=>bluetooth(false))],
 if(mode=='send'&&!wireless)...[
 const Radar(),Wrap(spacing:8,alignment:WrapAlignment.center,children:[button('Scan QR',Icons.qr_code_scanner,()=>scan(false)),button('QR image',Icons.image_outlined,()=>scan(true))]),
 for(final item in nearby.entries)ListTile(leading:const Icon(Icons.devices),title:Text(item.value),subtitle:Text(item.key),onTap:(){ip.text=item.key;refresh('Enter the receiver code');}),
 const SizedBox(height:12),TextField(controller:ip,decoration:const InputDecoration(labelText:'Receiver IPv4 address')),const SizedBox(height:10),
 Row(children:[Expanded(child:TextField(controller:pin,inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(4)],keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'4-digit code'))),const SizedBox(width:10),button('Pair',Icons.lock_outline,()=>connect())])],
 if(mode=='connected'&&!busy)...[
 const SizedBox(height:18),Wrap(spacing:8,runSpacing:6,children:[button('Files',Icons.add_photo_alternate_outlined,()=>pick(false)),button('Folder',Icons.folder_outlined,()=>pick(true)),button('Text',Icons.notes,textFile)]),
 if(!android)const Padding(padding:EdgeInsets.all(14),child:Text('Or drag files and folders here'))],
 if(queue.isNotEmpty&&!busy)...[SelectionPanel(queue,refresh),if(link!=null)FilledButton(onPressed:()=>guard(transmit),child:Text('Send / retry · '+queue.length.toString()))],
 if(busy)...[const SizedBox(height:18),Text(progress),const SizedBox(height:10),LinearProgressIndicator(value:progress.isEmpty?null:fraction,borderRadius:BorderRadius.circular(8),minHeight:9),Row(children:[TextButton(onPressed:(){paused=!paused;refresh();},child:Text(paused?'Resume':'Pause')),TextButton(onPressed:()=>reset('Cancelled. Pair again to resume.'),child:const Text('Cancel'))])],
 ],
 const SizedBox(height:14),Text(status,style:TextStyle(color:dark?mint:Colors.deepPurple)),
 ])))))));
 }
}
class SelectionPanel extends StatefulWidget{
 final Map<String,File> items;final VoidCallback update;
 const SelectionPanel(this.items,this.update,{super.key});
 @override State<SelectionPanel> createState()=>SelectionState();
}
class SelectionState extends State<SelectionPanel>{
 bool grid=false,ascending=true;String query='',type='All';
 String category(String x){final ext=p.extension(x).toLowerCase();return ['.jpg','.png','.gif','.webp','.jpeg'].contains(ext)?'Images':['.mp4','.mkv','.mov','.avi'].contains(ext)?'Videos':'Other';}
 @override Widget build(BuildContext c){
 final items=widget.items.keys.where((x)=>x.toLowerCase().contains(query)&&(type=='All'||type=='Folders'&&x.contains('/')||category(x)==type)).toList()..sort((a,b)=>ascending?a.compareTo(b):b.compareTo(a));
 return Column(children:[const SizedBox(height:16),Row(children:[Expanded(child:TextField(onChanged:(x)=>setState(()=>query=x.toLowerCase()),decoration:const InputDecoration(hintText:'Search selection'))),IconButton(onPressed:()=>setState(()=>ascending=!ascending),icon:const Icon(Icons.sort_by_alpha)),IconButton(onPressed:()=>setState(()=>grid=!grid),icon:Icon(grid?Icons.list:Icons.grid_view))]),
 SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[for(final s in ['All','Folders','Images','Videos','Other'])ChoiceChip(label:Text(s),selected:type==s,onSelected:(_)=>setState(()=>type=s))])),
 SizedBox(height:215,child:GridView.builder(gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:grid?2:1,mainAxisExtent:grid?100:65),itemCount:items.length,itemBuilder:(c,i){final x=items[i];return Card(child:Row(children:[const SizedBox(width:8),Icon(x.contains('/')?Icons.folder:Icons.insert_drive_file_outlined,color:Colors.tealAccent.shade700),const SizedBox(width:6),Expanded(child:Text(x,maxLines:grid?3:2,overflow:TextOverflow.ellipsis)),IconButton(onPressed:(){widget.items.remove(x);widget.update();},icon:const Icon(Icons.close,size:18))]));}))]);
 }
}
class Radar extends StatefulWidget{const Radar({super.key});@override State<Radar> createState()=>RadarState();}
class RadarState extends State<Radar> with SingleTickerProviderStateMixin{
 late final a=AnimationController(vsync:this,duration:const Duration(seconds:3))..repeat();
 @override void dispose(){a.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>SizedBox(height:172,child:Stack(alignment:Alignment.center,children:[RotationTransition(turns:a,child:Container(width:150,height:150,decoration:const BoxDecoration(shape:BoxShape.circle,gradient:SweepGradient(colors:[Colors.transparent,Color(0x996f51ee)])))),for(final n in [96.0,150.0])Container(width:n,height:n,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:const Color(0x607b63ff)))),Image.asset('logo.png',width:48)]));
}
Future<String> decodeImage(String path)async{
 final pic=im.decodeImage(await File(path).readAsBytes())!;
 final rgb=Int32List(pic.width*pic.height);
 int i=0;for(final v in pic){rgb[i++]=(v.r.toInt()<<16)|(v.g.toInt()<<8)|v.b.toInt();}
 return z.QRCodeReader().decode(zx.BinaryBitmap(zx.HybridBinarizer(zx.RGBLuminanceSource(pic.width,pic.height,rgb)))).text;
}
class CameraPage extends StatefulWidget{const CameraPage({super.key});@override State<CameraPage> createState()=>CameraState();}
class CameraState extends State<CameraPage>{
 bool done=false;cam.CameraController? controller;String hint='Starting camera…';
 @override void initState(){super.initState();if(!android)open();}
 Future<void> open()async{
 try{final devices=await cam.availableCameras();final cc=controller=cam.CameraController(devices.first,cam.ResolutionPreset.high,enableAudio:false);await cc.initialize();if(mounted)setState(()=>hint='Frame the QR and tap Scan');}
 catch(_){if(mounted)setState(()=>hint='Camera unavailable. Use QR image or PIN.');}
 }
 @override void dispose(){controller?.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const Text('Scan QR')),body:android?MobileScanner(onDetect:(b){for(final v in b.barcodes){if(!done&&v.rawValue!=null){done=true;Navigator.pop(c,v.rawValue);}}}):Column(children:[
 if(controller?.value.isInitialized==true)Expanded(child:cam.CameraPreview(controller!)),Text(hint),FilledButton(onPressed:()async{
 try{final shot=await controller!.takePicture();try{final value=await decodeImage(shot.path);if(c.mounted)Navigator.pop(c,value);}finally{await File(shot.path).delete();}}catch(_){if(mounted)setState(()=>hint='No QR found. Try again.');}
 },child:const Text('Scan'))]));
}
