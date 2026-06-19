import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'benchmark_logger.dart';

class StegoService {

  // DATA BENCHMARK EMBED
  // simpan hasil waktu proses penyisipan
  final List<int> embedPayloadLengths = [];

  final List<double> embedLoadCoverTimes = [];
  final List<double> embedLsbEmbeddingTimes = [];
  final List<double> embedSaveStegoTimes = [];
  final List<double> embedTotalTimes = [];

  // DATA BENCHMARK EXTRACT
  // simpan hasil waktu proses ekstraksi
  final List<double> extractLoadStegoTimes = [];
  final List<double> extractLsbExtractionTimes = [];
  final List<double> extractTotalTimes = [];

  // LAST EMBED TIME
  // simpan waktu embed terakhir untuk UI
  double lastEmbedLoadCoverTime = 0;
  double lastEmbedLsbEmbeddingTime = 0;
  double lastEmbedSaveStegoTime = 0;
  double lastEmbedTotalTime = 0;

  // LAST EXTRACT TIME
  // simpan waktu extract terakhir untuk UI
  double lastExtractLoadStegoTime = 0;
  double lastExtractLsbExtractionTime = 0;
  double lastExtractTotalTime = 0;

  // EMBED DATA
  // menyisipkan payload ke dalam gambar
  Future<File> embedData({
    required File imageFile,
    required Uint8List secretData,
  }) async {
    BenchmarkLogger.start("total_embed");

    // LOAD COVER IMAGE
    // baca dan decode gambar asli
    BenchmarkLogger.start("load_cover");

    final bytes =
        await imageFile.readAsBytes();

    img.Image? image =
        img.decodeImage(bytes);

    final loadCoverTime =
        BenchmarkLogger.end("load_cover");

    if (image == null) {
      throw Exception(
        "Image tidak valid",
      );
    }

    // CONVERT SECRET DATA TO BINARY
    // ubah payload byte menjadi bit
    List<int> binaryData = [];

    for (var byte in secretData) {
      for (int i = 7; i >= 0; i--) {
        binaryData.add(
          (byte >> i) & 1,
        );
      }
    }

    // CHECK CAPACITY
    // cek kapasitas RGB gambar
    final maxCapacity =
        image.width *
        image.height *
        3;

    if (binaryData.length >
        maxCapacity) {
      throw Exception(
        "Ukuran pesan terlalu besar untuk gambar ini",
      );
    }

    // LSB EMBEDDING PROCESS
    // menyisipkan bit ke LSB channel RGB
    BenchmarkLogger.start("lsb_embedding");

    int dataIndex = 0;

    // loop semua pixel gambar
    for (int y = 0;
        y < image.height;
        y++) {
      for (int x = 0;
          x < image.width;
          x++) {
        final pixel =
            image.getPixel(x, y);

        int r = pixel.r.toInt();

        int g = pixel.g.toInt();

        int b = pixel.b.toInt();

        // sisipkan bit ke channel R
        if (dataIndex <
            binaryData.length) {
          r = (r & 0xFE) |
              binaryData[dataIndex];

          dataIndex++;
        }

        // sisipkan bit ke channel G
        if (dataIndex <
            binaryData.length) {
          g = (g & 0xFE) |
              binaryData[dataIndex];

          dataIndex++;
        }

        // sisipkan bit ke channel B
        if (dataIndex <
            binaryData.length) {
          b = (b & 0xFE) |
              binaryData[dataIndex];

          dataIndex++;
        }

        // simpan kembali pixel yang sudah dimodifikasi
        image.setPixelRgb(
          x,
          y,
          r,
          g,
          b,
        );

        // berhenti jika seluruh bit sudah disisipkan
        if (dataIndex >=
            binaryData.length) {
          break;
        }
      }

      // berhenti dari loop baris jika data selesai
      if (dataIndex >=
          binaryData.length) {
        break;
      }
    }

    final embeddingTime =
        BenchmarkLogger.end("lsb_embedding");

    // SAVE STEGO IMAGE
    // simpan gambar hasil steganografi
    BenchmarkLogger.start("save_stego");

    final directory =
        await getTemporaryDirectory();

    final timestamp =
        DateTime.now()
            .millisecondsSinceEpoch;

    final outputPath =
        "${directory.path}/stego_$timestamp.png";

    final stegoBytes =
        img.encodePng(image);

    final stegoFile =
        File(outputPath);

    await stegoFile.writeAsBytes(
      stegoBytes,
    );

    final saveTime =
        BenchmarkLogger.end("save_stego");

    // TOTAL EMBED TIME
    // hitung total waktu embed
    final totalTime =
        BenchmarkLogger.end("total_embed");

    // SAVE LAST EMBED RESULT
    // simpan hasil terakhir
    lastEmbedLoadCoverTime = loadCoverTime;
    lastEmbedLsbEmbeddingTime = embeddingTime;
    lastEmbedSaveStegoTime = saveTime;
    lastEmbedTotalTime = totalTime;

    // SAVE EMBED BENCHMARK DATA
    // simpan data untuk median 5 run
    embedPayloadLengths.add(secretData.length);
    embedLoadCoverTimes.add(loadCoverTime);
    embedLsbEmbeddingTimes.add(embeddingTime);
    embedSaveStegoTimes.add(saveTime);
    embedTotalTimes.add(totalTime);

    // PRINT EMBED LOG
    // tampilkan log setiap proses embed
    print("\n=== EMBED BENCHMARK ===");
    print("Run ke              : ${embedTotalTimes.length}");
    print("Payload length      : ${secretData.length} byte");
    print("Load cover          : ${loadCoverTime.toStringAsFixed(2)} ms");
    print("LSB embedding       : ${embeddingTime.toStringAsFixed(2)} ms");
    print("Save stego          : ${saveTime.toStringAsFixed(2)} ms");
    print("Total embed         : ${totalTime.toStringAsFixed(2)} ms");
    print("========================\n");

    // MEDIAN EMBED 5 RUN
    // tampilkan median setiap 5 pengujian
    if (embedTotalTimes.length % 5 == 0) {
      print("\n=== MEDIAN EMBED BENCHMARK 5 RUN ===");
      print("Payload length      : ${_medianInt(embedPayloadLengths).toStringAsFixed(2)} byte");
      print("Load cover          : ${_medianDouble(embedLoadCoverTimes).toStringAsFixed(2)} ms");
      print("LSB embedding       : ${_medianDouble(embedLsbEmbeddingTimes).toStringAsFixed(2)} ms");
      print("Save stego          : ${_medianDouble(embedSaveStegoTimes).toStringAsFixed(2)} ms");
      print("Total embed         : ${_medianDouble(embedTotalTimes).toStringAsFixed(2)} ms");
      print("=====================================\n");

      embedPayloadLengths.clear();

      embedLoadCoverTimes.clear();
      embedLsbEmbeddingTimes.clear();
      embedSaveStegoTimes.clear();
      embedTotalTimes.clear();
    }

    return stegoFile;
  }

  // EXTRACT DATA
  // ambil payload dari gambar stego
  Future<Uint8List> extractData({
    required File imageFile,
  }) async {
    BenchmarkLogger.start("total_extract");

    // LOAD STEGO IMAGE
    // baca dan decode gambar stego
    BenchmarkLogger.start("load_stego");

    final bytes =
        await imageFile.readAsBytes();

    img.Image? image =
        img.decodeImage(bytes);

    final loadStegoTime =
        BenchmarkLogger.end("load_stego");

    if (image == null) {
      throw Exception(
        "Image tidak valid",
      );
    }

    // LSB EXTRACTION PROCESS
    // baca bit terakhir RGB
    BenchmarkLogger.start("lsb_extraction");

    List<int> bits = [];

    for (int y = 0;
        y < image.height;
        y++) {
      for (int x = 0;
          x < image.width;
          x++) {
        final pixel =
            image.getPixel(x, y);

        bits.add(
          pixel.r.toInt() & 1,
        );

        bits.add(
          pixel.g.toInt() & 1,
        );

        bits.add(
          pixel.b.toInt() & 1,
        );
      }
    }

    // CONVERT BIT TO BYTE
    // ubah kumpulan bit menjadi byte
    List<int> bytesData = [];

    for (int i = 0;
        i < bits.length;
        i += 8) {
      if (i + 8 > bits.length) {
        break;
      }

      int byte = 0;

      for (int j = 0;
          j < 8;
          j++) {
        byte =
            (byte << 1) |
            bits[i + j];
      }

      bytesData.add(byte);
    }

    final extractionTime =
        BenchmarkLogger.end("lsb_extraction");

    // TOTAL EXTRACT TIME
    // hitung total waktu extract
    final totalExtract =
        BenchmarkLogger.end("total_extract");

    // SAVE LAST EXTRACT RESULT
    // simpan hasil terakhir
    lastExtractLoadStegoTime = loadStegoTime;
    lastExtractLsbExtractionTime = extractionTime;
    lastExtractTotalTime = totalExtract;

    // SAVE EXTRACT BENCHMARK DATA
    // simpan data untuk median 5 run
    extractLoadStegoTimes.add(loadStegoTime);
    extractLsbExtractionTimes.add(extractionTime);
    extractTotalTimes.add(totalExtract);

    // PRINT DECODE LOG
    // tampilkan log setiap proses decode
    print("\n=== DECODE BENCHMARK ===");
    print("Run ke              : ${extractTotalTimes.length}");
    print("Load stego          : ${loadStegoTime.toStringAsFixed(2)} ms");
    print("LSB extraction      : ${extractionTime.toStringAsFixed(2)} ms");
    print("Total extract       : ${totalExtract.toStringAsFixed(2)} ms");
    print("Status              : SUCCESS");
    print("========================\n");

    // MEDIAN DECODE 5 RUN
    // tampilkan median setiap 5 pengujian
    if (extractTotalTimes.length % 5 == 0) {
      print("\n=== MEDIAN DECODE BENCHMARK 5 RUN ===");
      print("Load stego          : ${_medianDouble(extractLoadStegoTimes).toStringAsFixed(2)} ms");
      print("LSB extraction      : ${_medianDouble(extractLsbExtractionTimes).toStringAsFixed(2)} ms");
      print("Total extract       : ${_medianDouble(extractTotalTimes).toStringAsFixed(2)} ms");
      print("=====================================\n");

      extractLoadStegoTimes.clear();

      extractLsbExtractionTimes.clear();

      extractTotalTimes.clear();
    }

    return Uint8List.fromList(bytesData);
  }

  // MEDIAN INT
  // hitung median data integer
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
  // hitung median data desimal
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
}