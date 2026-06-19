import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class CryptoService {

  // ChaCha20-Poly1305 lib
  final algorithm = Chacha20.poly1305Aead();

  // enkripsi pesan menjadi ciphertext, nonce, dan MAC
  Future<Map<String, dynamic>> encryptMessage({
    required String message,
    required String key,
  }) async {
    print(
      "===== ENCRYPT START "
      "(${DateTime.now()}) =====",
    );

    print(
      "[CRYPTO] Plaintext length: "
      "${message.length} chars",
    );

    // TOTAL START
    // mulai hitung total waktu enkripsi
    final totalStart =
        DateTime.now();

    // KEY BYTES
    // ubah key string menjadi 32 byte
    final keyBytes = utf8.encode(
      key.padRight(32).substring(0, 32),
    );

    print(
      "[CRYPTO] Key length: "
      "${keyBytes.length} bytes",
    );

    final secretKey =
        SecretKey(keyBytes);

    // GENERATE NONCE
    // buat nonce random 12 byte
    final nonce =
        List<int>.generate(
      12,
      (_) => Random
          .secure()
          .nextInt(256),
    );

    print(
      "[CRYPTO] Nonce generated "
      "(${nonce.length} bytes)",
    );

    // proses enkripsi ChaCha20-Poly1305
    final encryptStart =
        DateTime.now();

    final secretBox =
        await algorithm.encrypt(
      utf8.encode(message),
      secretKey: secretKey,
      nonce: nonce,
    );

    final encryptEnd =
        DateTime.now();

    final encryptMs =
        encryptEnd
            .difference(encryptStart)
            .inMilliseconds;

    print(
      "[METRIC] Encryption: "
      "$encryptMs ms",
    );

    print(
      "[CRYPTO] Ciphertext length: "
      "${secretBox.cipherText.length} bytes",
    );

    print(
      "[CRYPTO] MAC length: "
      "${secretBox.mac.bytes.length} bytes",
    );

    print(
      "[CRYPTO] First 16 ciphertext bytes: "
      "${secretBox.cipherText.take(16).toList()}",
    );

    // hitung total waktu enkripsi
    final totalEnd =
        DateTime.now();

    final totalMs =
        totalEnd
            .difference(totalStart)
            .inMilliseconds;

    print(
      '[METRIC] "Encrypt Message" '
      'total: $totalMs ms',
    );

    print(
      "===== ENCRYPT END "
      "(${DateTime.now()}) =====",
    );

    // RETURN RESULT
    // kirim hasil enkripsi
    return {
      'cipherText': secretBox.cipherText,
      'nonce': nonce,
      'mac': secretBox.mac.bytes,
    };
  }

  // DECRYPT MESSAGE
  // verifikasi MAC dan kembalikan plaintext
  Future<String> decryptMessage({
    required List<int> cipherText,
    required List<int> nonce,
    required List<int> mac,
    required String key,
  }) async {
    print(
      "===== DECRYPT START "
      "(${DateTime.now()}) =====",
    );

    // TOTAL START
    // mulai hitung total waktu dekripsi
    final totalStart =
        DateTime.now();

    print(
      "[CRYPTO] Ciphertext length: "
      "${cipherText.length} bytes",
    );

    print(
      "[CRYPTO] Nonce length: "
      "${nonce.length} bytes",
    );

    print(
      "[CRYPTO] MAC length: "
      "${mac.length} bytes",
    );

    print(
      "[CRYPTO] First 16 ciphertext bytes: "
      "${cipherText.take(16).toList()}",
    );

    // KEY BYTES
    // ubah key string menjadi 32 byte
    final keyBytes = utf8.encode(
      key.padRight(32).substring(0, 32),
    );

    print(
      "[CRYPTO] Key length: "
      "${keyBytes.length} bytes",
    );

    final secretKey =
        SecretKey(keyBytes);

    // SECRET BOX
    // susun ciphertext, nonce, dan MAC untuk dekripsi
    final secretBox =
        SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(mac),
    );

    try {
      // DECRYPT PROCESS
      // verifikasi Poly1305 lalu dekripsi ChaCha20
      final decryptStart =
          DateTime.now();

      final clearText =
          await algorithm.decrypt(
        secretBox,
        secretKey: secretKey,
      );

      final decryptEnd =
          DateTime.now();

      final decryptMs =
          decryptEnd
              .difference(decryptStart)
              .inMilliseconds;

      print(
        "[METRIC] Decryption: "
        "$decryptMs ms",
      );

      // DECODE PLAINTEXT
      // ubah byte hasil dekripsi menjadi teks
      final decoded =
          utf8.decode(clearText);

      print(
        "[CRYPTO] Plaintext length: "
        "${decoded.length} chars",
      );

      print(
        "[CRYPTO] First 50 chars: "
        "${decoded.substring(
          0,
          decoded.length > 50
              ? 50
              : decoded.length,
        )}",
      );

      // TOTAL TIME
      // hitung total waktu dekripsi berhasil
      final totalEnd =
          DateTime.now();

      final totalMs =
          totalEnd
              .difference(totalStart)
              .inMilliseconds;

      print(
        '[METRIC] "Decrypt Message" '
        'total: $totalMs ms',
      );

      print(
        "===== DECRYPT SUCCESS "
        "(${DateTime.now()}) =====",
      );

      return decoded;
    } catch (e) {
      // DECRYPT FAILED
      // terjadi jika MAC tidak valid atau key salah
      print(
        "==== DECRYPT FAILED ====",
      );

      print(
        "[CRYPTO] Authentication failed",
      );

      print(
        "[CRYPTO] Error: $e",
      );

      // FAILED TIME
      // hitung waktu sampai proses gagal
      final totalEnd =
          DateTime.now();

      final totalMs =
          totalEnd
              .difference(totalStart)
              .inMilliseconds;

      print(
        '[METRIC] "Decrypt Message" '
        'failed after: $totalMs ms',
      );

      print(
        "===== DECRYPT END "
        "(${DateTime.now()}) =====",
      );

      rethrow;
    }
  }
}