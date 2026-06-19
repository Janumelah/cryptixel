import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'stego_service.dart';

// model data untuk menyimpan detail serangan
class AttackLogData {
  final String scenario;
  final String target;
  final int index;
  final int before;
  final int after;
  final String description;

  final int? endIndex;
  final int? totalModified;

  AttackLogData({
    required this.scenario,
    required this.target,
    required this.index,
    required this.before,
    required this.after,
    required this.description,
    this.endIndex,
    this.totalModified,
  });
}

class PayloadAttackService {
  // service untuk extract dan embed ulang payload
  final StegoService _stegoService = StegoService();

  // simpan log serangan terakhir
  AttackLogData? lastAttackLog;

  // ukuran bagian payload
  static const int lengthSize = 4;
  static const int nonceSize = 12;
  static const int tagSize = 16;

  // posisi length header pada payload
  int get lengthStart => 0;
  int get lengthEnd => lengthSize;

  // posisi nonce pada payload
  int get nonceStart => lengthSize;
  int get nonceEnd => lengthSize + nonceSize;

  // posisi Poly1305 tag pada payload
  int get tagStart => lengthSize + nonceSize;
  int get tagEnd => lengthSize + nonceSize + tagSize;

  // posisi awal ciphertext pada payload
  int get cipherStart => lengthSize + nonceSize + tagSize;

  // posisi akhir ciphertext mengikuti panjang payload
  int cipherEnd(int totalLength) => totalLength;

  // CLEAN PAYLOAD
  // ambil payload sesuai panjang asli
  Uint8List cleanPayload(Uint8List rawPayload) {
    if (rawPayload.length < cipherStart) {
      throw Exception("Payload terlalu pendek/tidak valid");
    }

    final byteData = ByteData.sublistView(rawPayload, 0, 4);
    final cipherLength = byteData.getUint32(0, Endian.big);

    final validPayloadLength =
        lengthSize + nonceSize + tagSize + cipherLength;

    if (validPayloadLength > rawPayload.length) {
      throw Exception("Payload length tidak sesuai hasil ekstraksi");
    }

    return Uint8List.fromList(
      rawPayload.sublist(0, validPayloadLength),
    );
  }

  // ubah byte ke format hexadecimal
  String hexByte(int value) {
    return "0x${value.toRadixString(16).padLeft(2, '0').toUpperCase()}";
  }

  // ubah byte ke format biner
  String binByte(int value) {
    return value.toRadixString(2).padLeft(8, '0');
  }

  // simpan detail serangan terakhir
  void _setAttackLog({
    required String scenario,
    required String target,
    required int index,
    required Uint8List original,
    required Uint8List modified,
    required String description,
    int? endIndex,
    int? totalModified,
  }) {
    lastAttackLog = AttackLogData(
      scenario: scenario,
      target: target,
      index: index,
      before: original[index],
      after: modified[index],
      description: description,
      endIndex: endIndex,
      totalModified: totalModified,
    );
  }

  // tampilkan struktur payload di terminal
  void printPayloadStructure(Uint8List payload) {
    final cipherLength = payload.length - cipherStart;

    print("");
    print("===== PAYLOAD STRUCTURE =====");
    print("Length Header : index 0-${lengthEnd - 1}");
    print("Nonce         : index $nonceStart-${nonceEnd - 1}");
    print("Tag/MAC       : index $tagStart-${tagEnd - 1}");
    print("Ciphertext    : index $cipherStart-${payload.length - 1}");
    print("Cipher length : $cipherLength bytes");
    print("Total payload : ${payload.length} bytes");
    print("=============================");
  }

  // tampilkan ringkasan byte yang berubah
  void printAttackGeneratorLog({
    required String scenario,
    required String target,
    required Uint8List original,
    required Uint8List modified,
    required int startIndex,
    required int endIndex,
    required String operation,
    required String description,
    int maxPreview = 8,
  }) {
    try {
      final changedIndexes = <int>[];

      for (int i = startIndex; i <= endIndex; i++) {
        if (original[i] != modified[i]) {
          changedIndexes.add(i);
        }
      }

      print("");
      print("===== ATTACK GENERATOR LOG =====");
      print("Scenario        : $scenario");
      print("Target Region   : $target");
      print("Target Range    : index $startIndex-$endIndex");
      print("Operation       : $operation");
      print("Total Modified  : ${changedIndexes.length} byte(s)");
      print("Description     : $description");

      if (changedIndexes.isNotEmpty) {
        print("------------------------------------------------");
        print("Changed Byte Detail:");

        final previewCount = changedIndexes.length < maxPreview
            ? changedIndexes.length
            : maxPreview;

        for (int i = 0; i < previewCount; i++) {
          final index = changedIndexes[i];

          print(
            "Index $index : ${original[index]} -> ${modified[index]} "
            "(${hexByte(original[index])} -> ${hexByte(modified[index])})",
          );
        }

        if (changedIndexes.length > maxPreview) {
          print(
            "... ${changedIndexes.length - maxPreview} more modified byte(s) not shown",
          );
        }

        print("------------------------------------------------");
        print("First Modified Index : ${changedIndexes.first}");
        print("Before Binary        : ${binByte(original[changedIndexes.first])}");
        print("After Binary         : ${binByte(modified[changedIndexes.first])}");
      } else {
        print("No byte difference detected.");
      }

      print("================================");
    } catch (e) {
      print("Attack generator log failed: $e");
    }
  }

  // APPLY PAYLOAD ATTACK
  // template utama untuk serangan bit-flip payload
  Future<File> _applyAttack(
    File stegoImage,
    String fileName,
    String attackTitle,
    String Function(Uint8List payload, Uint8List original) attackLogic,
  ) async {
    lastAttackLog = null;

    final attackStart = DateTime.now();

    // EXTRACT PAYLOAD
    // ambil payload dari gambar stego
    Uint8List rawPayload = await _stegoService.extractData(
      imageFile: stegoImage,
    );

    // CLEAN RAW PAYLOAD
    // potong payload sesuai panjang valid
    Uint8List payload = cleanPayload(rawPayload);
    Uint8List original = Uint8List.fromList(payload);

    // PRINT STRUCTURE
    // tampilkan struktur payload
    printPayloadStructure(payload);

    // RUN ATTACK LOGIC
    // jalankan skenario modifikasi payload
    String desc = attackLogic(payload, original);

    print("");
    print("===== ATTACK DETAIL =====");
    print("Scenario    : $attackTitle");
    print("Description : $desc");
    print("=========================");

    // SAVE ATTACK IMAGE
    // embed payload rusak ke gambar baru
    final result = await _saveAttackImage(
      originalImage: stegoImage,
      modifiedPayload: payload,
      fileName: fileName,
    );

    final attackEnd = DateTime.now();
    final attackMs = attackEnd.difference(attackStart).inMilliseconds;

    print("");
    print("===== ATTACK GENERATION SUCCESS =====");
    print("Output File : ${result.path}");
    print("Total Attack Generation Time : $attackMs ms");
    print("End Time    : ${DateTime.now()}");
    print("=====================================");

    return result;
  }

  // NONCE LOW ATTACK
  // ubah 1 bit pada byte pertama nonce
  Future<File> createNonceLowAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_nonce_low",
        "Nonce Low Attack",
        (p, o) {
          p[nonceStart] ^= 1;

          printAttackGeneratorLog(
            scenario: "Nonce Low Attack",
            target: "Nonce",
            original: o,
            modified: p,
            startIndex: nonceStart,
            endIndex: nonceStart,
            operation: "Bit Flip XOR 0x01",
            description: "1 bit pada byte pertama nonce dimodifikasi.",
          );

          _setAttackLog(
            scenario: "Nonce Low Attack",
            target: "Nonce",
            index: nonceStart,
            original: o,
            modified: p,
            endIndex: nonceStart,
            totalModified: 1,
            description: "1 bit pada byte pertama nonce dimodifikasi.",
          );

          return "1 bit pada byte pertama nonce dimodifikasi.";
        },
      );

  // NONCE HIGH ATTACK
  // ubah seluruh byte nonce
  Future<File> createNonceHighAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_nonce_high",
        "Nonce High Attack",
        (p, o) {
          for (int i = nonceStart; i < nonceEnd; i++) {
            p[i] ^= 1;
          }

          printAttackGeneratorLog(
            scenario: "Nonce High Attack",
            target: "Nonce",
            original: o,
            modified: p,
            startIndex: nonceStart,
            endIndex: nonceEnd - 1,
            operation: "Bit Flip XOR 0x01",
            description:
                "Seluruh 12 byte nonce dimodifikasi dari index $nonceStart sampai ${nonceEnd - 1}.",
          );

          _setAttackLog(
            scenario: "Nonce High Attack",
            target: "Nonce",
            index: nonceStart,
            original: o,
            modified: p,
            endIndex: nonceEnd - 1,
            totalModified: nonceSize,
            description:
                "Seluruh 12 byte nonce dimodifikasi dari index $nonceStart sampai ${nonceEnd - 1}.",
          );

          return "Seluruh 12 byte nonce dimodifikasi.";
        },
      );

  // CIPHERTEXT LOW ATTACK
  // ubah 1 bit pada byte pertama ciphertext
  Future<File> createCipherLowAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_ct_low",
        "Ciphertext Low Attack",
        (p, o) {
          p[cipherStart] ^= 1;

          printAttackGeneratorLog(
            scenario: "Ciphertext Low Attack",
            target: "Ciphertext",
            original: o,
            modified: p,
            startIndex: cipherStart,
            endIndex: cipherStart,
            operation: "Bit Flip XOR 0x01",
            description: "1 bit pada byte pertama ciphertext dimodifikasi.",
          );

          _setAttackLog(
            scenario: "Ciphertext Low Attack",
            target: "Ciphertext",
            index: cipherStart,
            original: o,
            modified: p,
            endIndex: cipherStart,
            totalModified: 1,
            description: "1 bit pada byte pertama ciphertext dimodifikasi.",
          );

          return "1 bit pada byte pertama ciphertext dimodifikasi.";
        },
      );

  // CIPHERTEXT HIGH ATTACK
  // ubah seluruh byte ciphertext
  Future<File> createCipherHighAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_ct_high",
        "Ciphertext High Attack",
        (p, o) {
          final end = cipherEnd(p.length);

          for (int i = cipherStart; i < end; i++) {
            p[i] ^= 1;
          }

          printAttackGeneratorLog(
            scenario: "Ciphertext High Attack",
            target: "Ciphertext",
            original: o,
            modified: p,
            startIndex: cipherStart,
            endIndex: end - 1,
            operation: "Bit Flip XOR 0x01",
            description:
                "Seluruh byte ciphertext dimodifikasi dari index $cipherStart sampai ${end - 1}.",
          );

          _setAttackLog(
            scenario: "Ciphertext High Attack",
            target: "Ciphertext",
            index: cipherStart,
            original: o,
            modified: p,
            endIndex: end - 1,
            totalModified: end - cipherStart,
            description:
                "Seluruh byte ciphertext dimodifikasi dari index $cipherStart sampai ${end - 1}.",
          );

          return "Seluruh byte ciphertext dimodifikasi.";
        },
      );

  // TAG LOW ATTACK
  // ubah 1 bit pada byte pertama tag
  Future<File> createTagLowAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_tag_low",
        "Tag Low Attack",
        (p, o) {
          p[tagStart] ^= 1;

          printAttackGeneratorLog(
            scenario: "Tag Low Attack",
            target: "Poly1305 Tag / MAC",
            original: o,
            modified: p,
            startIndex: tagStart,
            endIndex: tagStart,
            operation: "Bit Flip XOR 0x01",
            description: "1 bit pada byte pertama tag/MAC dimodifikasi.",
          );

          _setAttackLog(
            scenario: "Tag Low Attack",
            target: "Poly1305 Tag / MAC",
            index: tagStart,
            original: o,
            modified: p,
            endIndex: tagStart,
            totalModified: 1,
            description: "1 bit pada byte pertama tag/MAC dimodifikasi.",
          );

          return "1 bit pada byte pertama tag/MAC dimodifikasi.";
        },
      );

  // TAG HIGH ATTACK
  // ubah seluruh 16 byte tag
  Future<File> createTagHighAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_tag_high",
        "Tag High Attack",
        (p, o) {
          for (int i = tagStart; i < tagEnd; i++) {
            p[i] ^= 1;
          }

          printAttackGeneratorLog(
            scenario: "Tag High Attack",
            target: "Poly1305 Tag / MAC",
            original: o,
            modified: p,
            startIndex: tagStart,
            endIndex: tagEnd - 1,
            operation: "Bit Flip XOR 0x01",
            description:
                "Seluruh 16 byte tag/MAC dimodifikasi dari index $tagStart sampai ${tagEnd - 1}.",
          );

          _setAttackLog(
            scenario: "Tag High Attack",
            target: "Poly1305 Tag / MAC",
            index: tagStart,
            original: o,
            modified: p,
            endIndex: tagEnd - 1,
            totalModified: tagSize,
            description:
                "Seluruh 16 byte tag/MAC dimodifikasi dari index $tagStart sampai ${tagEnd - 1}.",
          );

          return "Seluruh 16 byte tag/MAC dimodifikasi.";
        },
      );

  // CIPHERTEXT TAG ATTACK
  // ubah 1 bit pada ciphertext dan tag
  Future<File> createCipherTagAttack({
    required File stegoImage,
  }) async =>
      _applyAttack(
        stegoImage,
        "attack_ct_tag",
        "Ciphertext + Tag Attack",
        (p, o) {
          p[cipherStart] ^= 1;
          p[tagStart] ^= 1;

          printAttackGeneratorLog(
            scenario: "Ciphertext + Tag Attack",
            target: "Ciphertext + Poly1305 Tag/MAC",
            original: o,
            modified: p,
            startIndex: tagStart,
            endIndex: cipherStart,
            operation: "Bit Flip XOR 0x01",
            description:
                "1 bit pada ciphertext dan tag/MAC dimodifikasi secara bersamaan.",
          );

          _setAttackLog(
            scenario: "Ciphertext + Tag Attack",
            target: "Ciphertext + Poly1305 Tag/MAC",
            index: cipherStart,
            original: o,
            modified: p,
            endIndex: tagStart,
            totalModified: 2,
            description:
                "1 bit pada ciphertext dan tag/MAC dimodifikasi secara bersamaan.",
          );

          return "1 bit pada ciphertext dan tag/MAC dimodifikasi.";
        },
      );

  // CROP 10 ATTACK
  // serangan cropping 10 persen
  Future<File> createCrop10Attack({
    required File stegoImage,
  }) async {
    return _createCroppingAttack(
      stegoImage: stegoImage,
      cropPercent: 10,
    );
  }

  // CROP 20 ATTACK
  // serangan cropping 20 persen
  Future<File> createCrop20Attack({
    required File stegoImage,
  }) async {
    return _createCroppingAttack(
      stegoImage: stegoImage,
      cropPercent: 20,
    );
  }

  // CROP 30 ATTACK
  // serangan cropping 30 persen
  Future<File> createCrop30Attack({
    required File stegoImage,
  }) async {
    return _createCroppingAttack(
      stegoImage: stegoImage,
      cropPercent: 30,
    );
  }

  // COMPRESSION Q50 ATTACK
  // serangan kompresi JPEG quality 50
  Future<File> createCompressionQ50Attack({
    required File stegoImage,
  }) async {
    return _createCompressionAttack(
      stegoImage: stegoImage,
      quality: 50,
    );
  }

  // COMPRESSION Q60 ATTACK
  // serangan kompresi JPEG quality 60
  Future<File> createCompressionQ60Attack({
    required File stegoImage,
  }) async {
    return _createCompressionAttack(
      stegoImage: stegoImage,
      quality: 60,
    );
  }

  // COMPRESSION Q70 ATTACK
  // serangan kompresi JPEG quality 70
  Future<File> createCompressionQ70Attack({
    required File stegoImage,
  }) async {
    return _createCompressionAttack(
      stegoImage: stegoImage,
      quality: 70,
    );
  }

  // CROPPING ATTACK
  // membuat gambar stego yang sudah dipotong
  Future<File> _createCroppingAttack({
    required File stegoImage,
    required int cropPercent,
  }) async {
    final attackStart = DateTime.now();

    print("");
    print("===== CROPPING ATTACK GENERATOR START =====");
    print("Scenario      : Cropping Attack");
    print("Modification  : Crop $cropPercent%");
    print("Input File    : ${stegoImage.path}");

    // LOAD IMAGE
    // baca gambar stego
    final bytes = await stegoImage.readAsBytes();
    final originalImage = img.decodeImage(bytes);

    if (originalImage == null) {
      throw Exception("Gambar tidak dapat dibaca untuk cropping attack");
    }

    // CROP SIZE
    // hitung area gambar yang dipotong
    final cropX = (originalImage.width * cropPercent / 100).round();
    final cropY = (originalImage.height * cropPercent / 100).round();

    final newWidth = originalImage.width - cropX;
    final newHeight = originalImage.height - cropY;

    if (newWidth <= 0 || newHeight <= 0) {
      throw Exception("Nilai cropping terlalu besar");
    }

    // APPLY CROP
    // potong gambar dari posisi tertentu
    final croppedImage = img.copyCrop(
      originalImage,
      x: cropX,
      y: cropY,
      width: newWidth,
      height: newHeight,
    );

    // SAVE CROPPED IMAGE
    // simpan hasil cropping attack
    final directory = await _prepareAttackDirectory();

    final outputPath =
        "${directory.path}/attack_crop_${cropPercent}_${DateTime.now().millisecondsSinceEpoch}.png";

    final outputFile = File(outputPath);
    await outputFile.writeAsBytes(
      Uint8List.fromList(
        img.encodePng(croppedImage),
      ),
    );

    final attackEnd = DateTime.now();
    final attackMs = attackEnd.difference(attackStart).inMilliseconds;

    print("Original Size : ${originalImage.width} x ${originalImage.height}");
    print("Crop Start    : x=$cropX, y=$cropY");
    print("Output Size   : $newWidth x $newHeight");
    print("Output File   : ${outputFile.path}");
    print("Analysis      : Cropping menghapus sebagian piksel sehingga bit LSB payload dapat hilang atau berubah urutan.");
    print("Total Time    : $attackMs ms");
    print("===== CROPPING ATTACK GENERATOR END =====");

    return outputFile;
  }

  // COMPRESSION ATTACK
  // membuat gambar stego melalui kompresi JPEG
  Future<File> _createCompressionAttack({
    required File stegoImage,
    required int quality,
  }) async {
    final attackStart = DateTime.now();

    print("");
    print("===== COMPRESSION ATTACK GENERATOR START =====");
    print("Scenario      : Compression Attack");
    print("Modification  : JPEG Quality $quality%");
    print("Input File    : ${stegoImage.path}");

    // LOAD IMAGE
    // baca gambar stego
    final bytes = await stegoImage.readAsBytes();
    final originalImage = img.decodeImage(bytes);

    if (originalImage == null) {
      throw Exception("Gambar tidak dapat dibaca untuk compression attack");
    }

    // JPEG COMPRESSION
    // ubah PNG menjadi JPEG lossy
    final jpegBytes = img.encodeJpg(
      originalImage,
      quality: quality,
    );

    // DECODE JPEG
    // baca kembali hasil JPEG
    final jpegImage = img.decodeJpg(
      Uint8List.fromList(jpegBytes),
    );

    if (jpegImage == null) {
      throw Exception("Hasil JPEG tidak dapat dikonversi kembali");
    }

    // SAVE COMPRESSED IMAGE
    // simpan kembali hasil sebagai PNG
    final directory = await _prepareAttackDirectory();

    final outputPath =
        "${directory.path}/attack_jpeg_q${quality}_${DateTime.now().millisecondsSinceEpoch}.png";

    final outputFile = File(outputPath);
    await outputFile.writeAsBytes(
      Uint8List.fromList(
        img.encodePng(jpegImage),
      ),
    );

    final attackEnd = DateTime.now();
    final attackMs = attackEnd.difference(attackStart).inMilliseconds;

    print("Original Size : ${originalImage.width} x ${originalImage.height}");
    print("JPEG Quality  : $quality%");
    print("Format Flow   : PNG stego-image -> JPEG Q$quality -> PNG");
    print("Output File   : ${outputFile.path}");
    print("Analysis      : Kompresi JPEG bersifat lossy dan dapat merusak bit LSB pada piksel.");
    print("Total Time    : $attackMs ms");
    print("===== COMPRESSION ATTACK GENERATOR END =====");

    return outputFile;
  }

  // PREPARE ATTACK DIRECTORY
  // folder penyimpanan hasil attack
  Future<Directory> _prepareAttackDirectory() async {
    final directory = Directory(
      "/storage/emulated/0/Download/Cryptixel",
    );

    if (!await directory.exists()) {
      await directory.create(
        recursive: true,
      );
    }

    return directory;
  }

  // SAVE ATTACK IMAGE
  // simpan gambar hasil serangan payload
  Future<File> _saveAttackImage({
    required File originalImage,
    required Uint8List modifiedPayload,
    required String fileName,
  }) async {
    print("");
    print("===== SAVE ATTACK IMAGE START =====");

    // PREPARE DIRECTORY
    // folder output
    final directory = Directory(
      "/storage/emulated/0/Download/Cryptixel",
    );

    if (!await directory.exists()) {
      await directory.create(
        recursive: true,
      );
    }

    final outputPath =
        "${directory.path}/${fileName}_${DateTime.now().millisecondsSinceEpoch}.png";

    // EMBED MODIFIED PAYLOAD
    // sisipkan payload yang sudah dimodifikasi
    File result = await _stegoService.embedData(
      imageFile: originalImage,
      secretData: modifiedPayload,
    );

    // COPY TO DOWNLOAD
    // salin hasil ke folder Cryptixel
    final renamed = await result.copy(
      outputPath,
    );

    print("Attack image saved:");
    print(renamed.path);
    print("===== SAVE ATTACK IMAGE END =====");

    return renamed;
  }

  // RANDOM FLIP
  // ubah beberapa byte payload secara acak
  Uint8List randomFlip({
    required Uint8List payload,
    required int totalFlip,
  }) {
    final random = Random();

    for (int i = 0; i < totalFlip; i++) {
      payload[random.nextInt(payload.length)] ^= 1;
    }

    return payload;
  }
}