import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;

class PayloadCapacityService {
  // PAYLOAD SIZE
  // ukuran bagian payload terenkripsi
  static const int lengthSize = 4;
  static const int nonceSize = 12;
  static const int tagSize = 16;

  // CRYPTO OVERHEAD
  // total tambahan dari length, nonce, dan tag
  static const int cryptoOverheadBytes =
      lengthSize + nonceSize + tagSize;

  // ANALYZE CAPACITY
  // hitung kapasitas gambar untuk menampung pesan
  Future<Map<String, dynamic>> analyzeCapacity({
    required File imageFile,
    int messageLength = 0,
    String? message,
  }) async {
    // LOAD IMAGE
    // baca gambar dari file
    final bytes = await imageFile.readAsBytes();

    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception("Gambar tidak valid");
    }

    // MESSAGE LENGTH
    // hitung panjang pesan dalam byte
    final messageLengthBytes =
        message == null
            ? messageLength
            : utf8.encode(message).length;

    // IMAGE PIXELS
    // hitung total pixel gambar
    final totalPixels =
        image.width * image.height;

    // CAPACITY BITS
    // kapasitas LSB dari channel RGB
    final capacityBits =
        totalPixels * 3;

    // CAPACITY BYTES
    // ubah kapasitas bit menjadi byte
    final capacityBytes =
        capacityBits ~/ 8;

    // MAX PLAINTEXT
    // kapasitas maksimal pesan asli
    final maxPlaintextBytes =
        capacityBytes - cryptoOverheadBytes;

    // USED PAYLOAD
    // total payload yang akan disisipkan
    final usedPayloadBytes =
        cryptoOverheadBytes + messageLengthBytes;

    // USED BITS
    // total payload dalam bentuk bit
    final usedBits =
        usedPayloadBytes * 8;

    // USAGE PERCENTAGE
    // persentase kapasitas yang digunakan
    final usagePercent =
        capacityBits == 0
            ? 0.0
            : (usedBits / capacityBits) * 100;

    // CAPACITY STATUS
    // cek apakah gambar cukup menampung pesan
    final isEnough =
        messageLengthBytes <= maxPlaintextBytes;

    // PRINT CAPACITY LOG
    // tampilkan hasil analisis kapasitas
    print("");
    print("========== PAYLOAD CAPACITY ANALYSIS ==========");
    print("Resolution           : ${image.width}x${image.height}");
    print("Total Pixels         : $totalPixels");
    print("Capacity             : $capacityBits bits");
    print("Capacity             : $capacityBytes bytes");
    print("Length Header        : $lengthSize bytes");
    print("Nonce                : $nonceSize bytes");
    print("Poly1305 Tag         : $tagSize bytes");
    print("Crypto Overhead      : $cryptoOverheadBytes bytes");
    print("Max Plaintext        : $maxPlaintextBytes bytes");
    print("Message Length       : $messageLengthBytes bytes");
    print("Used Payload         : $usedPayloadBytes bytes");
    print("Used Bits            : $usedBits bits");
    print("Usage Percentage     : ${usagePercent.toStringAsFixed(4)}%");
    print("Status               : ${isEnough ? "ENOUGH" : "NOT ENOUGH"}");
    print("================================================");

    // RETURN RESULT
    // kirim hasil analisis ke pemanggil fungsi
    return {
      "resolution": "${image.width}x${image.height}",
      "totalPixels": totalPixels,
      "capacityBits": capacityBits,
      "capacityBytes": capacityBytes,
      "lengthSize": lengthSize,
      "nonceSize": nonceSize,
      "tagSize": tagSize,
      "cryptoOverheadBytes": cryptoOverheadBytes,
      "maxPlaintextBytes": maxPlaintextBytes,
      "messageLength": messageLengthBytes,
      "usedPayloadBytes": usedPayloadBytes,
      "usedBits": usedBits,
      "usagePercent": usagePercent.toStringAsFixed(4),
      "isEnough": isEnough,
    };
  }
}