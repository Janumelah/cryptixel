import 'dart:typed_data';

class ManualChaCha20Poly1305Service {
  static const int keyLength = 32;
  static const int nonceLength = 12;
  static const int macLength = 16;

  // KONSTANTA UKURAN DATA
  // keyLength  = 32 byte / 256 bit
  // nonceLength = 12 byte / 96 bit
  // macLength = 16 byte / 128 bit

  // ENCRYPT
  // proses enkripsi AEAD
  static Map<String, Uint8List> encrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List plainText,
    Uint8List? aad,
  }) {
    _validateKeyAndNonce(
      key: key,
      nonce: nonce,
    );

    aad ??= Uint8List(0);

    // counter 0 menghasilkan one-time key Poly1305
    final polyKeyBlock = _chacha20Block(
      key: key,
      counter: 0,
      nonce: nonce,
    );

    // ambil 32 byte pertama untuk key Poly1305
    final polyKey = Uint8List.fromList(
      polyKeyBlock.sublist(0, 32),
    );

    // counter 1 digunakan untuk enkripsi plaintext
    final cipherText = _chacha20Xor(
      key: key,
      nonce: nonce,
      initialCounter: 1,
      input: plainText,
    );

    // hitung tag autentikasi Poly1305
    final mac = _poly1305AeadMac(
      polyKey: polyKey,
      aad: aad,
      cipherText: cipherText,
    );

    return {
      'cipherText': cipherText,
      'nonce': nonce,
      'mac': mac,
    };
  }

  // DECRYPT
  // proses verifikasi dan dekripsi
  static Uint8List decrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List cipherText,
    required Uint8List mac,
    Uint8List? aad,
  }) {
    _validateKeyAndNonce(
      key: key,
      nonce: nonce,
    );

    if (mac.length != macLength) {
      throw Exception('MAC harus 16 byte');
    }

    aad ??= Uint8List(0);

    // buat ulang Poly1305 key dari counter 0
    final polyKeyBlock = _chacha20Block(
      key: key,
      counter: 0,
      nonce: nonce,
    );

    final polyKey = Uint8List.fromList(
      polyKeyBlock.sublist(0, 32),
    );

    // hitung ulang MAC dari ciphertext
    final expectedMac = _poly1305AeadMac(
      polyKey: polyKey,
      aad: aad,
      cipherText: cipherText,
    );

    // bandingkan MAC sebelum dekripsi
    if (!_constantTimeEqual(mac, expectedMac)) {
      throw Exception('Poly1305 authentication failed');
    }

    // dekripsi dilakukan jika MAC valid
    final plainText = _chacha20Xor(
      key: key,
      nonce: nonce,
      initialCounter: 1,
      input: cipherText,
    );

    return plainText;
  }

  // CHACHA20 XOR
  // plaintext XOR keystream
  static Uint8List _chacha20Xor({
    required Uint8List key,
    required Uint8List nonce,
    required int initialCounter,
    required Uint8List input,
  }) {
    final output = Uint8List(input.length);

    int counter = initialCounter;
    int offset = 0;

    // proses data per blok 64 byte
    while (offset < input.length) {
      final keyStreamBlock = _chacha20Block(
        key: key,
        counter: counter,
        nonce: nonce,
      );

      final remaining = input.length - offset;
      final blockSize = remaining > 64 ? 64 : remaining;

      // XOR input dengan keystream
      for (int i = 0; i < blockSize; i++) {
        output[offset + i] =
            input[offset + i] ^ keyStreamBlock[i];
      }

      counter++;
      offset += 64;
    }

    return output;
  }

  // CHACHA20 BLOCK FUNCTION
  // membentuk keystream 64 byte
  static Uint8List _chacha20Block({
    required Uint8List key,
    required int counter,
    required Uint8List nonce,
  }) {
    final state = List<int>.filled(16, 0);

    // initial regs: konstanta "expand 32-byte k"
    state[0] = 0x61707865;
    state[1] = 0x3320646e;
    state[2] = 0x79622d32;
    state[3] = 0x6b206574;

    // key 256 bit diubah ke little endian
    for (int i = 0; i < 8; i++) {
      state[4 + i] = _load32(
        key,
        i * 4,
      );
    }

    // counter 32 bit
    state[12] = counter & 0xffffffff;

    // nonce 96 bit diubah ke little endian
    state[13] = _load32(nonce, 0);
    state[14] = _load32(nonce, 4);
    state[15] = _load32(nonce, 8);

    // operation regs: salinan state untuk diproses
    final workingState = List<int>.from(state);

    // 20 rounds = 10 double rounds
    for (int i = 0; i < 10; i++) {
      // column rounds
      _quarterRound(workingState, 0, 4, 8, 12);
      _quarterRound(workingState, 1, 5, 9, 13);
      _quarterRound(workingState, 2, 6, 10, 14);
      _quarterRound(workingState, 3, 7, 11, 15);

      // diagonal rounds
      _quarterRound(workingState, 0, 5, 10, 15);
      _quarterRound(workingState, 1, 6, 11, 12);
      _quarterRound(workingState, 2, 7, 8, 13);
      _quarterRound(workingState, 3, 4, 9, 14);
    }

    // matrix adder: operation regs + initial regs
    for (int i = 0; i < 16; i++) {
      workingState[i] =
          (workingState[i] + state[i]) & 0xffffffff;
    }

    // serializer: 16 word 32-bit menjadi 64 byte
    final output = Uint8List(64);

    for (int i = 0; i < 16; i++) {
      _store32(
        output,
        i * 4,
        workingState[i],
      );
    }

    return output;
  }

  // QUARTER ROUND
  // Operasi inti ChaCha20
  static void _quarterRound(
    List<int> x,
    int a,
    int b,
    int c,
    int d,
  ) {
    // Add, XOR, Rotate
    x[a] = (x[a] + x[b]) & 0xffffffff;
    x[d] = x[d] ^ x[a];
    x[d] = _rotateLeft32(x[d], 16);

    x[c] = (x[c] + x[d]) & 0xffffffff;
    x[b] = x[b] ^ x[c];
    x[b] = _rotateLeft32(x[b], 12);

    x[a] = (x[a] + x[b]) & 0xffffffff;
    x[d] = x[d] ^ x[a];
    x[d] = _rotateLeft32(x[d], 8);

    x[c] = (x[c] + x[d]) & 0xffffffff;
    x[b] = x[b] ^ x[c];
    x[b] = _rotateLeft32(x[b], 7);
  }

  // POLY1305 AEAD MAC
  // membentuk data MAC AEAD
  static Uint8List _poly1305AeadMac({
    required Uint8List polyKey,
    required Uint8List aad,
    required Uint8List cipherText,
  }) {
    final macInput = BytesBuilder();

    // masukkan AAD
    macInput.add(aad);
    macInput.add(
      _padding16(aad.length),
    );

    // masukkan ciphertext
    macInput.add(cipherText);
    macInput.add(
      _padding16(cipherText.length),
    );

    // masukkan panjang AAD
    macInput.add(
      _uint64LittleEndian(aad.length),
    );

    // masukkan panjang ciphertext
    macInput.add(
      _uint64LittleEndian(cipherText.length),
    );

    return _poly1305Mac(
      message: macInput.toBytes(),
      key: polyKey,
    );
  }

  // POLY1305 MAC
  // menghasilkan tag 128 bit
  static Uint8List _poly1305Mac({
    required Uint8List message,
    required Uint8List key,
  }) {
    if (key.length != 32) {
      throw Exception('Poly1305 key harus 32 byte');
    }

    // r = 16 byte pertama
    final rBytes = Uint8List.fromList(
      key.sublist(0, 16),
    );

    // s = 16 byte terakhir
    final sBytes = Uint8List.fromList(
      key.sublist(16, 32),
    );

    // clamp r sesuai aturan Poly1305
    rBytes[3] &= 15;
    rBytes[7] &= 15;
    rBytes[11] &= 15;
    rBytes[15] &= 15;

    rBytes[4] &= 252;
    rBytes[8] &= 252;
    rBytes[12] &= 252;

    final r = _littleEndianToBigInt(rBytes);
    final s = _littleEndianToBigInt(sBytes);

    // modulus Poly1305: 2^130 - 5
    final p = (BigInt.one << 130) - BigInt.from(5);

    // accumulator awal
    BigInt acc = BigInt.zero;

    // PBlock: proses pesan per 16 byte
    for (int offset = 0; offset < message.length; offset += 16) {
      final remaining = message.length - offset;
      final blockSize = remaining > 16 ? 16 : remaining;

      final block = Uint8List(blockSize + 1);

      for (int i = 0; i < blockSize; i++) {
        block[i] = message[offset + i];
      }

      // tambahkan byte 1 pada akhir block
      block[blockSize] = 1;

      final n = _littleEndianToBigInt(block);

      // MulAcc:
      // acc = (acc + n) * r mod p
      acc = ((acc + n) * r) % p;
    }

    // Final block:
    // tag = acc + s mod 2^128
    final tagNumber =
        (acc + s) % (BigInt.one << 128);

    return _bigIntToLittleEndian(
      tagNumber,
      16,
    );
  }

  // HELPER FUNCTIONS
  static void _validateKeyAndNonce({
    required Uint8List key,
    required Uint8List nonce,
  }) {
    // validasi panjang key
    if (key.length != keyLength) {
      throw Exception('Key harus 32 byte');
    }

    // validasi panjang nonce
    if (nonce.length != nonceLength) {
      throw Exception('Nonce harus 12 byte');
    }
  }

  static int _rotateLeft32(
    int value,
    int shift,
  ) {
    // rotasi kiri 32 bit
    value &= 0xffffffff;

    return ((value << shift) |
            (value >> (32 - shift))) &
        0xffffffff;
  }

  static int _load32(
    Uint8List input,
    int offset,
  ) {
    // baca 4 byte little endian
    return input[offset] |
        (input[offset + 1] << 8) |
        (input[offset + 2] << 16) |
        (input[offset + 3] << 24);
  }

  static void _store32(
    Uint8List output,
    int offset,
    int value,
  ) {
    // simpan 32 bit ke little endian
    output[offset] = value & 0xff;
    output[offset + 1] = (value >> 8) & 0xff;
    output[offset + 2] = (value >> 16) & 0xff;
    output[offset + 3] = (value >> 24) & 0xff;
  }

  static Uint8List _padding16(
    int length,
  ) {
    // padding agar kelipatan 16 byte
    final remainder = length % 16;

    if (remainder == 0) {
      return Uint8List(0);
    }

    return Uint8List(16 - remainder);
  }

  static Uint8List _uint64LittleEndian(
    int value,
  ) {
    // ubah panjang data ke 8 byte little endian
    final output = Uint8List(8);

    BigInt number = BigInt.from(value);

    for (int i = 0; i < 8; i++) {
      output[i] =
          (number & BigInt.from(0xff)).toInt();
      number = number >> 8;
    }

    return output;
  }

  static BigInt _littleEndianToBigInt(
    Uint8List bytes,
  ) {
    // ubah little endian ke BigInt
    BigInt result = BigInt.zero;

    for (int i = bytes.length - 1; i >= 0; i--) {
      result =
          (result << 8) + BigInt.from(bytes[i]);
    }

    return result;
  }

  static Uint8List _bigIntToLittleEndian(
    BigInt number,
    int length,
  ) {
    // ubah BigInt ke little endian
    final output = Uint8List(length);

    for (int i = 0; i < length; i++) {
      output[i] =
          (number & BigInt.from(0xff)).toInt();
      number = number >> 8;
    }

    return output;
  }

  static bool _constantTimeEqual(
    Uint8List a,
    Uint8List b,
  ) {
    // bandingkan MAC tanpa early exit
    if (a.length != b.length) {
      return false;
    }

    int diff = 0;

    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }

    return diff == 0;
  }
}