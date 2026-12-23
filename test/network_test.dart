import 'package:flutter_test/flutter_test.dart';
import 'package:swiftdrop/main.dart' show rankNetwork;
void main(){
 test('prefer Wi-Fi and Ethernet for nearby sharing',(){
 for(final a in ['Wi-Fi','wlan0','Ethernet','ap0']){
 for(final b in ['rmnet0','tun0','vEthernet','VirtualBox']){
 expect(rankNetwork(a),lessThan(rankNetwork(b)));
 }
 }
 });
}
