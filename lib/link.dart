import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as c;

const port=42765;
final rng=Random.secure();
Uint8List randomBytes(int n)=>Uint8List.fromList(List.generate(n,(_)=>rng.nextInt(256)));
bool local(String host){
 final ip=InternetAddress.tryParse(host);
 if(ip==null||ip.type!=InternetAddressType.IPv4||ip.address!=host)return false;
 final b=ip.rawAddress;
 return b[0]==10||b[0]==192&&b[1]==168||b[0]==172&&b[1]>=16&&b[1]<=31;
}
String safe(String path){
 if(path.length>1024||path.split('/').length>32)throw FormatException();
 for(final s in path.split('/')){
 if(s.isEmpty||s.trim()!=s||s.endsWith('.')||s.length>220||RegExp(r'[\\:*?"<>|\x00-\x1f]').hasMatch(s)||RegExp(r'^(con|prn|aux|nul|com[0-9]|lpt[0-9])($|\.)',caseSensitive:false).hasMatch(s))throw FormatException('Unsafe name');
 }
 return path;
}
Uint8List number(int n)=>(ByteData(8)..setUint64(0,n)).buffer.asUint8List();
class Link{
 final Socket socket;
 late final StreamIterator<Uint8List> input=StreamIterator(socket);
 Uint8List tail=Uint8List(0);
 final cipher=c.AesGcm.with256bits();
 late c.SecretKey key;
 late List<int> binding;
 Future<String> authenticate(List<int> seed)async{
 final alg=c.Ed25519(),identity=await alg.newKeyPairFromSeed(seed);
 final sig=await alg.sign([...binding,server?1:0],keyPair:identity);
 await send({'key':base64Encode((await identity.extractPublicKey()).bytes),'sig':base64Encode(sig.bytes)});
 final hello=await get();
 final pub=c.SimplePublicKey(base64Decode(hello['key']),type:c.KeyPairType.ed25519);
 final signed=c.Signature(base64Decode(hello['sig']),publicKey:pub);
 if(!await alg.verify([...binding,server?0:1],signature:signed))throw FormatException('Identity mismatch');
 return sha256.convert(pub.bytes).toString();
 }
 int sent=0,received=0;
 final bool server;
 Link(this.socket,this.server);
 void close(){socket.destroy();}
 Future<Uint8List> read(int n)async{
 final b=Uint8List(n);int i=0;
 while(i<n){
 if(tail.isEmpty){if(!await input.moveNext())throw SocketException('Disconnected');tail=input.current;}
 final k=min(n-i,tail.length);b.setRange(i,i+k,tail);i+=k;tail=Uint8List.sublistView(tail,k);
 }return b;
 }
 Future<String> hello()async{
 final x=c.X25519(),pair=await x.newKeyPair();
 final own=(await pair.extractPublicKey()).bytes;
 final salt=randomBytes(32);
 final material=[...own,...salt];
 socket.add(sha256.convert(material).bytes);await socket.flush();
 final commitment=await read(32);
 socket.add(material);await socket.flush();
 final other=await read(64);
 if(sha256.convert(other).toString()!=Digest(commitment).toString())throw FormatException('Handshake');
 final shared=await x.sharedSecretKey(keyPair:pair,remotePublicKey:c.SimplePublicKey(other.take(32).toList(),type:c.KeyPairType.x25519));
 final secret=await shared.extractBytes();
 if(secret.every((v)=>v==0))throw FormatException();
 final transcript=server?[...other,...material]:[...material,...other];
 binding=sha256.convert(transcript).bytes;
 final digest=Hmac(sha256,secret).convert(transcript).bytes;
 key=c.SecretKey(Hmac(sha256,digest).convert([1]).bytes);
 return Hmac(sha256,digest).convert([2]).toString().substring(0,8).toUpperCase();
 }
 Future<void> write(List<int> bytes)async{
 final nonce=[server?1:0,0,0,0,...number(sent++)];
 final box=await cipher.encrypt(bytes,secretKey:key,nonce:nonce);
 final data=box.concatenation(nonce:false);
 socket.add(number(data.length));socket.add(data);await socket.flush();
 }
 Future<Uint8List> next()async{
 final n=ByteData.sublistView(await read(8)).getUint64(0);
 if(n<16||n>1048592)throw FormatException();
 final raw=await read(n);
 return Uint8List.fromList(await cipher.decrypt(c.SecretBox(raw.sublist(0,n-16),nonce:[server?0:1,0,0,0,...number(received++)],mac:c.Mac(raw.sublist(n-16))),secretKey:key));
 }
 Future<void> send(Object obj)=>write(utf8.encode(jsonEncode(obj)));
 Future<Map> get()async=>jsonDecode(utf8.decode(await next())) as Map;
}
