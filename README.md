# SwiftDrop 0.8

A rebuild of SwiftDrop for Android and Windows x64. Install this version on both endpoints. It does not use the old 0.5 pairing format. Once installed, the app requires no accounts, external APIs or internet service.

## Install

Sign into GitHub with access to this private repository. Open [Actions](../../actions/workflows/build.yml), choose a successful full build and download the SwiftDrop artifact. Extract it before opening files.

* On Windows run SwiftDrop-Setup-x64.exe for the current account, or extract the portable ZIP and keep the EXE and its DLLs together. The installer is unsigned. Permit private network access in Windows Firewall when prompted. If discovery is blocked, allow inbound UDP and TCP 42765 for this app on your private LAN only.
* On Android 8 or newer open SwiftDrop.apk. Android may require permission for the installer. This development build uses the generated Flutter debug signing configuration. A new runner can generate a different certificate. Back up your data before replacing builds. The application ID is app.swiftdrop.swiftdrop.
* On first use select a visible folder such as Documents/SwiftDrop. On Android use the system folder grant. Choose a local folder for offline use. Change the location from Library. Temporary copies and incomplete transfers need extra free space.

## Share

1. Join the same private Wi-Fi or mobile hotspot. Either 2.4 or 5 GHz works if peers can communicate. Turn off client isolation on your own network if necessary.
2. Tap Receive on one device. On the other, tap Send. Select the receiver and enter its four digits, enter the IP manually or scan the QR. Allow camera access only for scanning. A saved QR image is supported.
3. Compare all eight verification characters on both devices in person. Decline any mismatch. Approve each incoming file. Either side can send in turn. Keep both apps open.
4. Select files, folders or text. Review and remove items in the queue before sending. On Windows, drop files or folders onto the window. Android also accepts shared items. To resume after interruption, reconnect and offer the unchanged file again. Existing different content at a destination name must be renamed first.

## Build on a Windows development machine

Install Flutter stable with Android and Windows support, Visual Studio C++ desktop tools, Java 21, Android SDK, Python and Inno Setup 6. In a clean checkout run `pwsh ./build.ps1` in PowerShell 7. The script generates the native scaffolding, runs tests, then places builds in output. Build dependencies require internet during compilation only. Keep production signing keys outside this repository.

## Scope

This version uses private IPv4 LANs. Native Wi-Fi Direct negotiation, automatic fastest-link selection and automatic transport switching are outstanding. File selection uses OS dialogs and an in-app review grid. Folder sharing sends nested files and skips empty directories. Transfers are sequential. The app uses SHA-256 and encrypted sessions, but it has not received a security audit. Do not treat test results for the older app as device validation for this version.

See [Protocol](PROTOCOL.md) and [Validation](TESTING.md).

## Android direct Bluetooth

Enable Bluetooth on both Android phones. Tap Bluetooth receive and allow visibility on one. Tap Bluetooth send on the other. Allow Nearby Devices (location for scanning on older Android). Enter the four digits and choose the receiving phone. Android may ask for Bluetooth pairing. Compare the verification characters before approving. The list includes paired or discoverable Bluetooth Classic devices even if they lack SwiftDrop. Use system pairing and rescan if necessary. Files travel directly over secure RFCOMM using the same encrypted transfer protocol, with no Wi-Fi or data required. Keep both apps foregrounded. Regular Send and Receive use the existing Wi-Fi or hotspot path. Transport selection is manual. Physical testing pending.

## Offline Wi-Fi
On supported Android phones choose Create offline Wi-Fi and grant nearby or location permission. Join the displayed network from the second phone or PC via Wi-Fi settings. Select Send there and pair within two minutes. Both peers may send after approval. Disconnect to release the local hotspot. Windows peers can use an existing shared LAN or hotspot. Network ranking prefers physical LAN interfaces over cellular and virtual interfaces. Actual throughput and band depend on hardware and Android settings.
