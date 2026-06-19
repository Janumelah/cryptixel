import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class PureLsbService {
  // LENGTH SIZE
  // ukuran header panjang pesan
  static const int lengthSize = 4;

  // ENCODE BENCHMARK DATA
  // simpan data waktu proses encode
  final List<int> encodePayloadLengths = [];

  final List<double> encodeLoadCoverTimes = [];
  final List<double> encodeEmbeddingTimes = [];
  final List<double> encodeSaveStegoTimes = [];
  final List<double> encodeTotalEmbedTimes = [];

  // DECODE BENCHMARK DATA
  // simpan data waktu proses decode
  final List<double> decodeExtractionTimes = [];
  final List<double> decodeTotalExtractTimes = [];

  // EMBED MESSAGE
  // sisipkan pesan langsung ke gambar dengan LSB
  Future<File> embedMessage({
    required File imageFile,
    required String message,
  }) async {
    final totalStart = DateTime.now();

    // LOAD COVER IMAGE
    // baca gambar cover dari file
    final loadStart = DateTime.now();

    final bytes = await imageFile.readAsBytes();

    final image = img.decodeImage(bytes);

    final loadCoverTime =
        DateTime.now()
            .difference(loadStart)
            .inMicroseconds /
        1000;

    if (image == null) {
      throw Exception("Gambar tidak valid");
    }

    // MESSAGE TO BYTE
    // ubah pesan teks menjadi byte
    final messageBytes =
        Uint8List.fromList(message.codeUnits);

    // LENGTH HEADER
    // simpan panjang pesan dalam 4 byte
    final lengthBytes = ByteData(4)
      ..setUint32(
        0,
        messageBytes.length,
        Endian.big,
      );

    // PAYLOAD BUILD
    // gabungkan panjang pesan dan isi pesan
    final payload = Uint8List.fromList([
      ...lengthBytes.buffer.asUint8List(),
      ...messageBytes,
    ]);

    // CAPACITY CHECK
    // cek kapasitas gambar untuk menampung payload
    final totalBits = payload.length * 8;

    final capacity = image.width * image.height * 3;

    if (totalBits > capacity) {
      throw Exception(
        "Pesan terlalu besar untuk gambar ini",
      );
    }

    // LSB EMBEDDING
    // sisipkan bit payload ke RGB gambar
    final embedStart = DateTime.now();

    int bitIndex = 0;

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);

        int r = pixel.r.toInt();
        int g = pixel.g.toInt();
        int b = pixel.b.toInt();

        // EMBED TO R
        // sisipkan bit ke channel merah
        if (bitIndex < totalBits) {
          r = _setLsb(
            r,
            _getBit(payload, bitIndex),
          );
          bitIndex++;
        }

        // EMBED TO G
        // sisipkan bit ke channel hijau
        if (bitIndex < totalBits) {
          g = _setLsb(
            g,
            _getBit(payload, bitIndex),
          );
          bitIndex++;
        }

        // EMBED TO B
        // sisipkan bit ke channel biru
        if (bitIndex < totalBits) {
          b = _setLsb(
            b,
            _getBit(payload, bitIndex),
          );
          bitIndex++;
        }

        // UPDATE PIXEL
        // simpan pixel yang sudah diubah
        image.setPixelRgb(
          x,
          y,
          r,
          g,
          b,
        );

        if (bitIndex >= totalBits) {
          break;
        }
      }

      if (bitIndex >= totalBits) {
        break;
      }
    }

    final lsbEmbeddingTime =
        DateTime.now()
            .difference(embedStart)
            .inMicroseconds /
        1000;

    // SAVE STEGO IMAGE
    // simpan gambar hasil pure LSB
    final saveStart = DateTime.now();

    final directory =
        await getTemporaryDirectory();

    final outputPath =
        "${directory.path}/pure_lsb_${DateTime.now().millisecondsSinceEpoch}.png";

    final outputFile = File(outputPath);

    await outputFile.writeAsBytes(
      Uint8List.fromList(
        img.encodePng(image),
      ),
    );

    final saveStegoTime =
        DateTime.now()
            .difference(saveStart)
            .inMicroseconds /
        1000;

    // TOTAL ENCODE TIME
    // hitung total waktu encode
    final totalEmbedTime =
        DateTime.now()
            .difference(totalStart)
            .inMicroseconds /
        1000;

    // SAVE ENCODE DATA
    // simpan data benchmark encode
    encodePayloadLengths.add(payload.length);
    encodeLoadCoverTimes.add(loadCoverTime);
    encodeEmbeddingTimes.add(lsbEmbeddingTime);
    encodeSaveStegoTimes.add(saveStegoTime);
    encodeTotalEmbedTimes.add(totalEmbedTime);

    // PRINT ENCODE LOG
    // tampilkan hasil benchmark encode
    print("");
    print("========== PURE LSB ENCODE BENCHMARK ==========");
    print("Run ke-${encodeTotalEmbedTimes.length}");
    print("Payload length (byte) : ${payload.length}");
    print("Load cover (ms)       : ${loadCoverTime.toStringAsFixed(2)}");
    print("LSB embedding (ms)    : ${lsbEmbeddingTime.toStringAsFixed(2)}");
    print("Save stego (ms)       : ${saveStegoTime.toStringAsFixed(2)}");
    print("Total embed (ms)      : ${totalEmbedTime.toStringAsFixed(2)}");
    print("Output file           : ${outputFile.path}");
    print("Status                : SUCCESS");
    print("===============================================");

    // MEDIAN ENCODE
    // tampilkan median setiap 5 kali encode
    if (encodeTotalEmbedTimes.length % 5 == 0) {
      print("");
      print("========== MEDIAN PURE LSB ENCODE 5 RUN ==========");
      print("Payload length (byte) : ${_medianInt(encodePayloadLengths).toStringAsFixed(2)}");
      print("Load cover (ms)       : ${_medianDouble(encodeLoadCoverTimes).toStringAsFixed(2)}");
      print("LSB embedding (ms)    : ${_medianDouble(encodeEmbeddingTimes).toStringAsFixed(2)}");
      print("Save stego (ms)       : ${_medianDouble(encodeSaveStegoTimes).toStringAsFixed(2)}");
      print("Total embed (ms)      : ${_medianDouble(encodeTotalEmbedTimes).toStringAsFixed(2)}");
      print("==================================================");

      encodePayloadLengths.clear();

      encodeLoadCoverTimes.clear();
      encodeEmbeddingTimes.clear();
      encodeSaveStegoTimes.clear();
      encodeTotalEmbedTimes.clear();
    }

    return outputFile;
  }

  // EXTRACT MESSAGE
  // ambil pesan dari gambar pure LSB
  Future<String> extractMessage({
    required File imageFile,
  }) async {
    final totalStart = DateTime.now();

    // LOAD STEGO IMAGE
    // baca gambar stego dari file
    final bytes = await imageFile.readAsBytes();

    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception("Gambar tidak valid");
    }

    // LSB EXTRACTION
    // ambil bit terakhir dari RGB gambar
    final extractionStart = DateTime.now();

    final allBits = <int>[];

    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);

        allBits.add(pixel.r.toInt() & 1);
        allBits.add(pixel.g.toInt() & 1);
        allBits.add(pixel.b.toInt() & 1);
      }
    }

    // PAYLOAD VALIDATION
    // cek minimal data panjang pesan
    if (allBits.length < 32) {
      throw Exception("Payload tidak valid");
    }

    // READ LENGTH HEADER
    // ambil 4 byte pertama sebagai panjang pesan
    final lengthBytes = Uint8List(4);

    for (int i = 0; i < 32; i++) {
      final byteIndex = i ~/ 8;
      lengthBytes[byteIndex] =
          (lengthBytes[byteIndex] << 1) | allBits[i];
    }

    final messageLength =
        ByteData.sublistView(lengthBytes)
            .getUint32(0, Endian.big);

    final messageBitLength = messageLength * 8;

    // MESSAGE LENGTH CHECK
    // cek apakah panjang pesan masih valid
    if (32 + messageBitLength > allBits.length) {
      throw Exception(
        "Payload rusak atau panjang pesan tidak valid",
      );
    }

    // READ MESSAGE BYTES
    // ubah bit pesan menjadi byte
    final messageBytes =
        Uint8List(messageLength);

    for (int i = 0; i < messageBitLength; i++) {
      final bit = allBits[32 + i];

      final byteIndex = i ~/ 8;

      messageBytes[byteIndex] =
          (messageBytes[byteIndex] << 1) | bit;
    }

    final lsbExtractionTime =
        DateTime.now()
            .difference(extractionStart)
            .inMicroseconds /
        1000;

    // BYTE TO MESSAGE
    // ubah byte menjadi teks
    final message =
        String.fromCharCodes(messageBytes);

    // TOTAL DECODE TIME
    // hitung total waktu decode
    final totalExtractTime =
        DateTime.now()
            .difference(totalStart)
            .inMicroseconds /
        1000;

    // SAVE DECODE DATA
    // simpan data benchmark decode
    decodeExtractionTimes.add(lsbExtractionTime);
    decodeTotalExtractTimes.add(totalExtractTime);

    // PRINT DECODE LOG
    // tampilkan hasil benchmark decode
    print("");
    print("========== PURE LSB DECODE BENCHMARK ==========");
    print("Run ke-${decodeTotalExtractTimes.length}");
    print("Message length        : $messageLength bytes");
    print("LSB extraction (ms)   : ${lsbExtractionTime.toStringAsFixed(2)}");
    print("Total extract pesan (ms) : ${totalExtractTime.toStringAsFixed(2)}");
    print("Recovered text        : $message");
    print("Status                : SUCCESS");
    print("===============================================");

    // MEDIAN DECODE
    // tampilkan median setiap 5 kali decode
    if (decodeTotalExtractTimes.length % 5 == 0) {
      print("");
      print("========== MEDIAN PURE LSB DECODE 5 RUN ==========");
      print("LSB extraction (ms)      : ${_medianDouble(decodeExtractionTimes).toStringAsFixed(2)}");
      print("Total extract pesan (ms) : ${_medianDouble(decodeTotalExtractTimes).toStringAsFixed(2)}");
      print("==================================================");

      decodeExtractionTimes.clear();

      decodeTotalExtractTimes.clear();
    }

    return message;
  }

  // MEDIAN INT
  // hitung nilai median untuk data integer
  double _medianInt(
    List<int> values,
  ) {
    final sorted =
        List<int>.from(values)..sort();

    final middle =
        sorted.length ~/ 2;

    if (sorted.length % 2 == 1) {
      return sorted[middle].toDouble();
    } else {
      return (
        sorted[middle - 1] +
        sorted[middle]
      ) / 2;
    }
  }

  // MEDIAN DOUBLE
  // hitung nilai median untuk data desimal
  double _medianDouble(
    List<double> values,
  ) {
    final sorted =
        List<double>.from(values)..sort();

    final middle =
        sorted.length ~/ 2;

    if (sorted.length % 2 == 1) {
      return sorted[middle];
    } else {
      return (
        sorted[middle - 1] +
        sorted[middle]
      ) / 2;
    }
  }

  // GET BIT
  // ambil bit tertentu dari payload
  int _getBit(
    Uint8List data,
    int bitIndex,
  ) {
    final byteIndex = bitIndex ~/ 8;

    final bitOffset = 7 - (bitIndex % 8);

    return (data[byteIndex] >> bitOffset) & 1;
  }

  // SET LSB
  // ubah bit terakhir nilai RGB
  int _setLsb(
    int value,
    int bit,
  ) {
    return (value & 0xFE) | bit;
  }
}