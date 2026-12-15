import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swiftdrop/main.dart' as app;

// Reuse the shipping widgets, setting up a local fixture instead of acquiring permissions.
class Demo extends app.DropApp {
  const Demo();
  @override
  DemoState createState() => DemoState();
}
class DemoState extends app.DropState {
  @override
  String get name => defaultTargetPlatform == TargetPlatform.android ? 'Pixel 8' : 'Home PC';
  @override
  Future<void> guard(Future<void> Function() action) async {}
}

void main() {
  testWidgets('SwiftDrop screen captures', (t) async {
    SharedPreferences.setMockInitialValues({});
    app.prefs=await SharedPreferences.getInstance();
    await t.runAsync(() async {
      final regular=File('font.ttf').readAsBytesSync();
      final bold=File('bold.ttf').readAsBytesSync();
      for (final face in ['Roboto','Segoe UI','Roboto_0','Arial','Arial_0','Ahem','sans-serif']) {
        await (FontLoader(face)
          ..addFont(Future.value(ByteData.sublistView(regular)))
          ..addFont(Future.value(ByteData.sublistView(bold)))).load();
      }
      await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    addTearDown(() {debugDefaultTargetPlatformOverride=null;t.view.resetPhysicalSize();t.view.resetDevicePixelRatio();});
    for(final mobile in [true,false]) {
      final kind=mobile?'android':'windows';
      debugDefaultTargetPlatformOverride=mobile?TargetPlatform.android:TargetPlatform.windows;
      final scale=mobile?2.0:1.25;
      t.view.devicePixelRatio=scale;
      t.view.physicalSize=(mobile?const Size(392,824):const Size(1024,704))*scale;
      final key=GlobalKey();
      await t.pumpWidget(RepaintBoundary(key:key,child:const Demo()));
      await t.runAsync(() async {
        await precacheImage(const AssetImage('logo.png'),t.element(find.byType(Scaffold)));
      });
      final s=t.state<DemoState>(find.byType(Demo));
      s.folder='SwiftDrop';
      s.own='192.168.1.22'; s.token='preview';s.code='4821';
      for(final page in ['home','receive','send']) {
        s.mode=page;
        s.refresh(page=='home'?'':page=='send'?'Choose a device or enter its address':'Waiting for a sender · expires in 2 minutes');
        await t.pump();
        await t.pump(const Duration(milliseconds:500));
        await t.pump(const Duration(milliseconds:250));
        final boundary=key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        await t.runAsync(() async {
          final img=await boundary.toImage(pixelRatio:scale);
          final data=await img.toByteData(format:ui.ImageByteFormat.png);
          File('screens/$kind-$page.png').writeAsBytesSync(data!.buffer.asUint8List());
          img.dispose();
        });
      }
      WidgetsBinding.instance.removeObserver(s);
      await t.pumpWidget(const SizedBox());
    }
  });
}
