# Verification guide

Run build.ps1 in a fresh checkout. The automated loopback tests cover path rejection, private addresses, X25519 agreement, authenticated encrypted messages in both directions and large size metadata. Large metadata is not a large file benchmark.

Before release, exercise Android to Android, Android to Windows, Windows to Android and Windows to Windows with two physical endpoints. Disable cellular data and disconnect WAN. Test private Wi-Fi and hotspot networks separately.

- Select a destination, revoke its permission, restore it, and verify all completed files in the system file manager.
- Verify UDP discovery and manual address fallback. Decline incorrect fingerprints. Check wrong PIN, expiration, five attempts, camera denial and QR image pairing.
- Send nested folders, Unicode filenames, APK, ZIP, empty files, images and text in both directions. Verify source and destination SHA-256 independently.
- Interrupt midway through a file larger than 10 GiB. Reconnect and verify the partial offset, final digest, free-space behavior, duplicate handling and cancellation.
- Check Windows firewall prompts, uninstall, dark and light themes, Android shares, camera access, Windows drop and search on small displays.
- Record sustained MiB/s for 2.4 GHz and 5 GHz separately with device models, storage and signal conditions.
