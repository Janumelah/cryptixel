import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class CryptoTestService {

  // ChaCha20-Poly1305 lib
  final algorithm = Chacha20.poly1305Aead();

  // enkripsi pesan dengan nonce dari luar
  Future<Map<String, Uint8List>> encryptWithNonce({
    required String message,
    required String key,
    required Uint8List nonce,
  }) async {
    // VALIDASI NONCE
    // nonce ChaCha20-Poly1305 harus 12 byte
    if (nonce.length != 12) {
      throw Exception('Nonce harus 12 byte');
    }

    // ubah key string menjadi 32 byte
    final keyBytes = Uint8List.fromList(
      utf8.encode(
        key.padRight(32).substring(0, 32),
      ),
    );

    final secretKey = SecretKey(keyBytes);

    // ubah plaintext menjadi byte
    final messageBytes = Uint8List.fromList(
      utf8.encode(message),
    );

    // ENCRYPT PROCESS
    // hasilkan ciphertext, nonce, dan MAC
    final secretBox = await algorithm.encrypt(
      messageBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    // RETURN RESULT
    // kirim hasil enkripsi untuk dibandingkan
    return {
      'cipherText': Uint8List.fromList(secretBox.cipherText),
      'nonce': Uint8List.fromList(secretBox.nonce),
      'mac': Uint8List.fromList(secretBox.mac.bytes),
    };
  }

  // DECRYPT WITH INPUT
  // dekripsi data dari ciphertext, nonce, dan MAC
  Future<String> decryptWithInput({
    required Uint8List cipherText,
    required Uint8List nonce,
    required Uint8List mac,
    required String key,
  }) async {
    // VALIDASI NONCE
    // nonce harus 12 byte
    if (nonce.length != 12) {
      throw Exception('Nonce harus 12 byte');
    }

    // VALIDASI MAC
    // tag Poly1305 harus 16 byte
    if (mac.length != 16) {
      throw Exception('MAC harus 16 byte');
    }

    // ubah key string menjadi 32 byte
    final keyBytes = Uint8List.fromList(
      utf8.encode(
        key.padRight(32).substring(0, 32),
      ),
    );

    final secretKey = SecretKey(keyBytes);

    // susun data untuk verifikasi dan dekripsi
    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(mac),
    );

    // DECRYPT PROCESS
    // verifikasi MAC lalu kembalikan plaintext
    final clearText = await algorithm.decrypt(
      secretBox,
      secretKey: secretKey,
    );

    // RETURN PLAINTEXT
    // ubah byte hasil dekripsi menjadi teks
    return utf8.decode(clearText);
  }
}