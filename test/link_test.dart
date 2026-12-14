import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftdrop/link.dart';
void main(){
 test('local addresses and safe paths',(){
 expect(local('192.168.44.1'),true);expect(local('8.8.8.8'),false);
 for(final s in ['../a','C:/x','NUL.txt','a//b','a/..','/x']){expect(()=>safe(s),throwsFormatException);}
 expect(safe('Pictures/Trip.jpg'),'Pictures/Trip.jpg');
 });
 test('encrypted duplex',()async{
 final listener=await ServerSocket.bind(InternetAddress.loopbackIPv4,0);
 final accept=listener.first;
 final a=Link(await Socket.connect(listener.address,listener.port),false),b=Link(await accept,true);
 try{
 final codes=await Future.wait([a.hello(),b.hello()]);expect(codes.first,codes.last);
 final ids=await Future.wait([a.authenticate(randomBytes(32)),b.authenticate(randomBytes(32))]);
 expect(ids.first,isNot(ids.last));
 await a.send({'size':10737418363});expect((await b.get())['size'],10737418363);
 final data=randomBytes(65536);await b.write(data);expect(await a.next(),data);
 final reverse=randomBytes(1024*1024);
 await Future.wait([a.write(reverse),b.next().then((v)=>expect(v,reverse))]);
 a.sent++;
 await a.send({'invalid':true});
 await expectLater(b.get(),throwsA(anything));
 }finally{a.close();b.close();await listener.close();}
 });
}
