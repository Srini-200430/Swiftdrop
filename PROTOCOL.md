# SWIFT6

Discovery sends SWIFT6? via UDP 42765. Receivers respond to the source with SWIFT6 followed by a space and the local device name. Discovery and names are unauthenticated. QR text contains SWIFT6, the private IPv4 address and a 24-byte base64url token separated by spaces.

TCP 42765 carries one session. Each endpoint commits with SHA-256 to its ephemeral X25519 public key and random salt (32 bytes each), receives the peer commitment, then reveals and verifies the materials. HMAC-SHA256 keyed by the shared secret covers client material then server material. HMAC under that result over byte 1 yields the AES-256 key. Byte 2 yields the comparison digest. Users compare the first eight hex characters on both screens before the sender releases the PIN or QR token. The PIN is not an encryption key. A receiver allows five connection attempts in a two-minute window.

Records carry an unsigned 64-bit big-endian length and AES-GCM ciphertext with a 16-byte tag. The 12-byte nonce consists of direction (client 0, server 1), three zero bytes and a big-endian 64-bit monotonic counter beginning at zero. Each direction has its own counter. Maximum payload is 1 MiB.

Inside the encrypted channel each endpoint signs SHA-256 of the transcript plus a role byte using its persistent Ed25519 identity. Library remembers public key fingerprints without bypassing approval. Sessions time out after idle checks at 15-minute intervals.

After names, proof and acceptance, the sender transmits JSON with offer (relative slash path), size and SHA-256 hash. The receiver approves each file and replies with ack equal to partial byte count or -1 for rejection. Raw encrypted chunks follow to the advertised total. Receiver verifies the full digest and stored copy before acknowledging total size. Equal existing content is accepted without duplication. A corrupt partial fails final verification and is discarded. Simultaneous offers require reconnecting.
