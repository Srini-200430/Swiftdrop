$ErrorActionPreference='Stop'
if ($env:JAVA_HOME) { flutter config --jdk-dir "$env:JAVA_HOME" }
function CheckBuild { if ($LASTEXITCODE -ne 0) { throw "Command failed with $LASTEXITCODE" } }
if (!$env:TARGET) {
  $env:TARGET='Windows'
  & $PSCommandPath
  $env:TARGET='Android'
  try { & $PSCommandPath } finally { Remove-Item Env:TARGET }
  return
}
$platforms=if ($env:TARGET -eq 'Android') {'android'} else {'android,windows'}
flutter create --no-pub --platforms=$platforms --org app.swiftdrop --project-name swiftdrop .
CheckBuild
Remove-Item test/widget_test.dart -ErrorAction SilentlyContinue
python -m pip install pillow
CheckBuild
New-Item -ItemType Directory -Force windows/runner/resources
python logo.py
CheckBuild
$m='android/app/src/main/AndroidManifest.xml'
$s=Get-Content $m -Raw
if (!$s.Contains('android.intent.action.SEND_MULTIPLE')) {
$s=$s.Replace('<application','<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/><uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/><uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="32"/><uses-permission android:name="android.permission.CHANGE_WIFI_STATE"/><uses-permission android:name="android.permission.ACCESS_WIFI_STATE"/><uses-permission android:name="android.permission.NEARBY_WIFI_DEVICES" android:usesPermissionFlags="neverForLocation"/><uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation"/><uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/><uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE"/><uses-permission android:name="android.permission.INTERNET"/><uses-permission android:name="android.permission.CAMERA"/><uses-feature android:name="android.hardware.camera" android:required="false"/><application').Replace('android:label="swiftdrop"','android:label="SwiftDrop"')
$s=$s.Replace('</activity>','<intent-filter><action android:name="android.intent.action.SEND"/><category android:name="android.intent.category.DEFAULT"/><data android:mimeType="*/*"/></intent-filter><intent-filter><action android:name="android.intent.action.SEND_MULTIPLE"/><category android:name="android.intent.category.DEFAULT"/><data android:mimeType="*/*"/></intent-filter></activity>')
Set-Content $m $s
}
Copy-Item MainActivity.kt android/app/src/main/kotlin/app/swiftdrop/swiftdrop/MainActivity.kt
$gradle='android/app/build.gradle.kts'
Set-Content $gradle ((Get-Content $gradle -Raw).Replace('minSdk = flutter.minSdkVersion','minSdk = 26'))
Add-Content android/gradle.properties "`nkotlin.incremental=false`n"
if ($env:TARGET -ne 'Android') {
$runner='windows/runner/main.cpp'
Set-Content $runner ((Get-Content $runner -Raw).Replace('L"swiftdrop"', 'L"SwiftDrop"'))
}
if ($env:TARGET -eq 'Android') {
  $originalZone=Get-Content lib/drop_zone.dart -Raw
  $originalPubspec=Get-Content pubspec.yaml -Raw
  Copy-Item platform/android_zone.dart lib/drop_zone.dart -Force
  Set-Content pubspec.yaml ((Get-Content pubspec.yaml) | Where-Object { $_ -notmatch '^  desktop_drop:' })
}
flutter pub get
CheckBuild
 dart format lib test
CheckBuild
flutter analyze lib test --no-fatal-infos --no-fatal-warnings
CheckBuild
flutter test
CheckBuild
New-Item -Type Directory -Force output
if ($env:TARGET -ne 'Android') {
flutter build windows --release
CheckBuild
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" setup.iss
CheckBuild
Compress-Archive build/windows/x64/runner/Release/* output/SwiftDrop-Windows-x64.zip -Force
}
if ($env:TARGET -ne 'Windows') {
flutter build apk --release --no-tree-shake-icons
CheckBuild
Copy-Item build/app/outputs/flutter-apk/app-release.apk output/SwiftDrop.apk
Set-Content lib/drop_zone.dart $originalZone
Set-Content pubspec.yaml $originalPubspec
}
Get-FileHash output/* | Format-Table -AutoSize | Out-String -Width 250 | Set-Content output/SHA256.txt
