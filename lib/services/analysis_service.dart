// library untuk file, perhitungan log, dan pemrosesan gambar
import 'dart:io';
import 'dart:math';

import 'package:image/image.dart' as img;

class AnalysisService {

  // hitung kualitas visual antara gambar asli dan stego
  Future<Map<String, dynamic>> analyzeImages({
    required File originalImage,
    required File stegoImage,
  }) async {
    // LOAD ORIGINAL IMAGE
    // baca gambar asli dari file
    final originalBytes =
        await originalImage.readAsBytes();

    final original =
        img.decodeImage(originalBytes);

    // LOAD STEGO IMAGE
    // baca gambar stego dari file
    final stegoBytes =
        await stegoImage.readAsBytes();

    final stego =
        img.decodeImage(stegoBytes);

    // VALIDASI IMAGE
    // pastikan kedua gambar berhasil dibaca
    if (original == null || stego == null) {
      throw Exception(
        "Image tidak valid",
      );
    }

    // VALIDASI RESOLUSI
    // MSE dan PSNR harus dibandingkan pada ukuran gambar yang sama
    if (original.width != stego.width ||
        original.height != stego.height) {
      throw Exception(
        "Resolusi gambar berbeda",
      );
    }

    // MSE VALUE
    // variabel untuk menyimpan total selisih kuadrat piksel
    double mse = 0;

    // jumlah seluruh piksel pada gambar
    final totalPixels =
        original.width * original.height;

    // bandingkan setiap piksel pada gambar asli dan stego
    for (int y = 0;
        y < original.height;
        y++) {
      for (int x = 0;
          x < original.width;
          x++) {

        // ambil piksel pada posisi yang sama
        final originalPixel =
            original.getPixel(x, y);

        final stegoPixel =
            stego.getPixel(x, y);

        // RGB DIFFERENCE
        // hitung selisih nilai warna R, G, dan B
        final rDiff =
            originalPixel.r -
            stegoPixel.r;

        final gDiff =
            originalPixel.g -
            stegoPixel.g;

        final bDiff =
            originalPixel.b -
            stegoPixel.b;

        // SQUARED ERROR
        // jumlahkan selisih kuadrat dari setiap channel RGB
        mse +=
            (rDiff * rDiff) +
            (gDiff * gDiff) +
            (bDiff * bDiff);
      }
    }

    // FINAL MSE
    // rata-rata selisih kuadrat seluruh piksel dan channel RGB
    mse =
        mse /
        (totalPixels * 3);

    // PSNR VALUE
    // nilai kualitas citra dalam satuan desibel
    double psnr;

    // PSNR CALC
    // jika MSE 0, berarti gambar identik
    if (mse == 0) {
      psnr = double.infinity;
    } else {
      psnr =
          10 *
          log(
            (255 * 255) / mse,
          ) /
          ln10;
    }

    // ukuran file stego dalam MB
    final sizeMB =
        stegoImage.lengthSync() /
        (1024 * 1024);

    // RETURN RESULT
    // kirim hasil analisis ke pemanggil fungsi
    return {
      "mse":
          mse.toStringAsFixed(6),

      "psnr":
          psnr.isInfinite
              ? "Infinity"
              : psnr.toStringAsFixed(3),

      "resolution":
          "${original.width}x${original.height}",

      "sizeMB":
          sizeMB.toStringAsFixed(2),
    };
  }
}