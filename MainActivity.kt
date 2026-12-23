package app.swiftdrop.swiftdrop
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract as D
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

import android.bluetooth.*
import android.content.*
import android.os.Build
import java.net.Socket
import java.util.UUID

class MainActivity: FlutterActivity(){
 private val radio by lazy { getSystemService(BluetoothManager::class.java)?.adapter }
 private val serviceId=UUID.fromString("bb55b045-3b84-4616-883f-c9806c3989dc")
 private var permission:MethodChannel.Result?=null
 private var receiver:BroadcastReceiver?=null
 @Volatile private var listener:BluetoothServerSocket?=null
 @Volatile private var rf:BluetoothSocket?=null
 @Volatile private var pipe:Socket?=null
 private var active=false
 private fun stopRadio(){
  if(!active)return
  active=false
  receiver?.let{runCatching{unregisterReceiver(it)}}
  receiver=null
  runCatching{radio?.cancelDiscovery()}
  runCatching{listener?.close()};listener=null
  runCatching{rf?.close()};rf=null
  runCatching{pipe?.close()};pipe=null
 }
 private var spot:android.net.wifi.WifiManager.LocalOnlyHotspotReservation?=null
 private var request:MethodChannel.Result?=null
 private fun host(){
  val result=request?:return
  try{
   val wifi=applicationContext.getSystemService(android.net.wifi.WifiManager::class.java)
   wifi.startLocalOnlyHotspot(object:android.net.wifi.WifiManager.LocalOnlyHotspotCallback(){
    override fun onStarted(r:android.net.wifi.WifiManager.LocalOnlyHotspotReservation){
     if(request!==result){r.close();return}
     request=null
     val name=if(Build.VERSION.SDK_INT>=30)r.softApConfiguration.ssid else r.wifiConfiguration?.SSID
     val password=if(Build.VERSION.SDK_INT>=30)r.softApConfiguration.passphrase else r.wifiConfiguration?.preSharedKey
     if(name.isNullOrEmpty()||password.isNullOrEmpty()){r.close();result.error("wifi","Use the system hotspot instead",null);return}
     spot=r;result.success(listOf(name,password))
    }
    override fun onFailed(reason:Int){if(request===result){request=null;result.error("wifi","Enable Wi-Fi and Location or use a manual hotspot ($reason)",null)}}
   },android.os.Handler(mainLooper))
  }catch(e:Exception){request=null;result.error("wifi",e.message,null)}
 }
 override fun onDestroy(){spot?.close();request=null;stopRadio();super.onDestroy()}
 override fun onRequestPermissionsResult(requestCode:Int,permissions:Array<out String>,grantResults:IntArray){
  if(requestCode==82){
   if(grantResults.firstOrNull()==0)host() else {request?.error("wifi","Nearby permission denied",null);request=null}
   return
  }
  if(requestCode!=81){super.onRequestPermissionsResult(requestCode,permissions,grantResults);return}
  permission?.success(grantResults.isNotEmpty()&&grantResults.all{it==0});permission=null
 }
 private fun bluetooth(engine:FlutterEngine){
  val channel=MethodChannel(engine.dartExecutor.binaryMessenger,"drop/radio")
  channel.setMethodCallHandler{call,result->
   try{
    if(call.method=="stop"){stopRadio();result.success(null);return@setMethodCallHandler}
    if(call.method=="permission"){
     val required=if(Build.VERSION.SDK_INT>=31)arrayOf("android.permission.BLUETOOTH_SCAN","android.permission.BLUETOOTH_CONNECT","android.permission.BLUETOOTH_ADVERTISE") else arrayOf("android.permission.ACCESS_FINE_LOCATION")
     if(required.all{checkSelfPermission(it)==0})result.success(true)
     else if(permission==null){permission=result;requestPermissions(required,81)}
     else result.success(false)
     return@setMethodCallHandler
    }
    val adapter=radio?:error("Bluetooth unavailable")
    check(adapter.isEnabled){"Enable Bluetooth on both phones first"}
    stopRadio()
    active=true
    val session=call.argument<String>("session")!!
    fun event(method:String,arg:String){runOnUiThread{channel.invokeMethod(method,listOf(session,arg))}}
    if(call.method=="scan"){
     fun found(d:BluetoothDevice){
      if(d.type!=BluetoothDevice.DEVICE_TYPE_LE)event("device",d.address+"|"+(d.name?:d.address))
     }
     adapter.bondedDevices.forEach{found(it)}
     val discovery=object:BroadcastReceiver(){
      override fun onReceive(context:Context,i:Intent){
       if(i.action==BluetoothDevice.ACTION_FOUND)i.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)?.let{found(it)}
      }
     }
     val filter=IntentFilter(BluetoothDevice.ACTION_FOUND)
     if(Build.VERSION.SDK_INT>=33)registerReceiver(discovery,filter,Context.RECEIVER_EXPORTED) else registerReceiver(discovery,filter)
     receiver=discovery
     if(!adapter.startDiscovery())event("notice","Scan unavailable. Pair in Bluetooth settings and try again.")
    }else{
     val port=call.argument<Int>("port")!!
     val key=call.argument<ByteArray>("key")!!
     val address=call.argument<String>("address")
     val server=if(address==null)adapter.listenUsingRfcommWithServiceRecord("SwiftDrop",serviceId) else null
     listener=server
     val client=address?.let{adapter.getRemoteDevice(it).createRfcommSocketToServiceRecord(serviceId)}
     rf=client
     if(server!=null)startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE).putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION,120))
     else adapter.cancelDiscovery()
     Thread{
      try{
       val device=client?.apply{connect()}?:server!!.accept(120000)
       server?.close()
       val local=Socket("127.0.0.1",port)
       runOnUiThread{
        if(!active || (server!=null && listener!==server) || (client!=null && rf!==client)){
         local.close();device.close()
        }else{
         rf=device;pipe=local
         fun pump(up:Boolean){
          Thread{
           try{
            if(up){
             local.getOutputStream().write(key)
             device.inputStream.copyTo(local.getOutputStream(),65536)
            }else local.getInputStream().copyTo(device.outputStream,65536)
           }catch(_:Exception){}finally{runCatching{local.close()};runCatching{device.close()}}
          }.start()
         }
         pump(true);pump(false)
        }
       }
      }catch(e:Exception){event("failure","Bluetooth connection ended. Retry or pair in system settings.")}
     }.start()
    }
    result.success(null)
   }catch(e:Exception){stopRadio();result.error("bluetooth",e.message,null)}
  }
 }
 private var pending:MethodChannel.Result?=null
 private var share:Intent?=null
 private val prefs by lazy { getSharedPreferences("drop",0) }
 override fun onNewIntent(i:Intent){ super.onNewIntent(i);share=i }
 override fun configureFlutterEngine(engine:FlutterEngine){
  super.configureFlutterEngine(engine)
  bluetooth(engine)
  share=intent
  MethodChannel(engine.dartExecutor.binaryMessenger,"drop").setMethodCallHandler{ c,r ->
   if(c.method=="host"){
    if(request!=null){r.error("wifi","Already starting",null);return@setMethodCallHandler}
    spot?.close();spot=null;request=r
    val permissionName=if(Build.VERSION.SDK_INT>=33)"android.permission.NEARBY_WIFI_DEVICES" else "android.permission.ACCESS_FINE_LOCATION"
    if(checkSelfPermission(permissionName)==0)host() else requestPermissions(arrayOf(permissionName),82)
   }else if(c.method=="endHost"){spot?.close();spot=null;r.success(null)}
   else if(c.method=="choose"||c.method=="source"){
    if(pending!=null){r.success(null);return@setMethodCallHandler}
    pending=r;startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(3 or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION),if(c.method=="source")74 else 73)
   }else if(c.method=="open"){
    try{startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(root(),"vnd.android.document/directory").addFlags(1));r.success(true)}catch(e:Exception){r.success(false)}
   }else{
    val shared=if(c.method=="share")share else null
    if(c.method=="share")share=null
    Thread{
     try{
      val v:Any?=when(c.method){
       "location"->try{val u=root();children(u);D.getDocumentId(u)}catch(e:Exception){null}
       "save"->save(File(c.argument<String>("file")!!),c.argument<String>("name")!!,c.argument<String>("hash")!!)
       "share"->importFiles(shared)
       else->null
      }
      runOnUiThread{r.success(v)}
     }catch(e:Exception){runOnUiThread{r.error("storage",e.message,null)}}
    }.start()
   }
  }
 }
 override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
  if(requestCode!=73&&requestCode!=74){super.onActivityResult(requestCode,resultCode,data);return}
  val r=pending;pending=null
  try{
   val u=data?.data
   if(resultCode!=Activity.RESULT_OK||u==null){r?.success(null);return}
   if(requestCode==74){
    Thread{
     try{
      val from=D.buildDocumentUriUsingTree(u,D.getTreeDocumentId(u))
      val folderName=contentResolver.query(from,arrayOf(D.Document.COLUMN_DISPLAY_NAME),null,null,null)?.use{if(it.moveToFirst())it.getString(0) else null}?:"Folder"
      val base=File(cacheDir,java.util.UUID.randomUUID().toString())
      fun child(d:File,n:String):File{
       require(n.isNotBlank()&&n!="."&&n!=".."&&File(n).name==n)
       return File(d,n)
      }
      val target=child(base,folderName)
      fun copyTree(dir:Uri,out:File,depth:Int){
       require(depth<32&&out.mkdirs())
       for((name,doc) in children(dir)){
        val dst=child(out,name)
        if(contentResolver.getType(doc)==D.Document.MIME_TYPE_DIR)copyTree(doc,dst,depth+1)
        else contentResolver.openInputStream(doc)!!.use{src->dst.outputStream().use{src.copyTo(it,262144)}}
       }
      }
      try{copyTree(from,target,0)}catch(e:Exception){base.deleteRecursively();throw e}
      runOnUiThread{r?.success(target.path)}
     }catch(e:Exception){runOnUiThread{r?.error("source",e.message,null)}}
    }.start()
    return
   }
   contentResolver.takePersistableUriPermission(u,3)
   prefs.edit().putString("folder",u.toString()).apply()
   r?.success(D.getTreeDocumentId(u))
  }catch(e:Exception){r?.error("folder",e.message,null)}
 }
 private fun root():Uri{
  val u=Uri.parse(prefs.getString("folder",null)?:error("Choose a folder"))
  return D.buildDocumentUriUsingTree(u,D.getTreeDocumentId(u))
 }
 private fun children(u:Uri):Map<String,Uri>{
  val m=mutableMapOf<String,Uri>()
  val q=D.buildChildDocumentsUriUsingTree(u,D.getDocumentId(u))
  contentResolver.query(q,arrayOf(D.Document.COLUMN_DISPLAY_NAME,D.Document.COLUMN_DOCUMENT_ID),null,null,null)!!.use{
   while(it.moveToNext())m[it.getString(0)]=D.buildDocumentUriUsingTree(u,it.getString(1))
  };return m
 }
 private fun save(file:File,path:String,hash:String):String{
  val list=path.split('/')
  require(list.all{it.isNotBlank()&&it!="."&&it!=".."})
  var u=root()
  for(n in list.dropLast(1))u=children(u)[n]?:D.createDocument(contentResolver,u,D.Document.MIME_TYPE_DIR,n)!!
  val name=list.last()
  fun digest(v:Uri):String{
   val h=MessageDigest.getInstance("SHA-256")
   contentResolver.openInputStream(v)!!.use{stream->
    val b=ByteArray(262144)
    while(true){val k=stream.read(b);if(k<0)break;h.update(b,0,k)}
   }
   return h.digest().joinToString(""){"%02x".format(it)}
  }
  val existing=children(u)[name]
  if(existing!=null){require(digest(existing)==hash){"Name already in use"};return path}
  val v=D.createDocument(contentResolver,u,"application/octet-stream",name)!!
  try{
   file.inputStream().use{src->contentResolver.openOutputStream(v)!!.use{src.copyTo(it,262144)}}
   require(digest(v)==hash)
  }catch(e:Exception){D.deleteDocument(contentResolver,v);throw e}
  return path
 }
 @Suppress("DEPRECATION")
 private fun importFiles(i:Intent?):List<String>{
  if(i==null||i.action !in listOf(Intent.ACTION_SEND,Intent.ACTION_SEND_MULTIPLE))return emptyList()
  val uris=if(i.action==Intent.ACTION_SEND_MULTIPLE)i.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty() else listOfNotNull(i.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
  val dir=File(cacheDir,java.util.UUID.randomUUID().toString());dir.mkdirs()
  if(uris.isEmpty()){val text=i.getStringExtra(Intent.EXTRA_TEXT)?:return emptyList();return listOf(File(dir,"Message.txt").apply{writeText(text)}.path)}
  return uris.mapIndexed{idx,u->
   require(u.scheme=="content" && checkCallingOrSelfUriPermission(u,1)==0)
   val name=contentResolver.query(u,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)?.use{if(it.moveToFirst())it.getString(0) else null}?:"Shared-$idx"
   require(name.isNotEmpty()&&name!="."&&name!=".."&&File(name).name==name)
   val out=File(File(dir,idx.toString()).apply{mkdirs()},name)
   contentResolver.openInputStream(u)!!.use{src->out.outputStream().use{src.copyTo(it)}}
   out.path
  }
 }
}
