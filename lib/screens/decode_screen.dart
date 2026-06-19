import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/colors.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_textfield.dart';

import '../services/crypto_service.dart';
import '../services/stego_service.dart';
import '../services/decryption_attempt_service.dart';

class DecodeMessageScreen extends StatefulWidget {
  const DecodeMessageScreen({super.key});

  @override
  State<DecodeMessageScreen> createState() => _DecodeScreenState();
}

class _DecodeScreenState extends State<DecodeMessageScreen> {
  // KEY CONTROLLER
  // ambil input key dari user
  final TextEditingController keyController =
      TextEditingController();

  // service untuk dekripsi ChaCha20-Poly1305
  final cryptoService = CryptoService();

  // service untuk ekstraksi payload dari gambar
  final stegoService = StegoService();

  // service untuk membatasi percobaan dekripsi gagal
  final DecryptionAttemptService _attemptService =
      DecryptionAttemptService();

  // menyimpan gambar stego yang dipilih
  File? selectedImage;

  // menyimpan hasil pesan dekripsi
  String outputMessage = "";

  // penanda proses sedang berjalan
  bool isLoading = false;

  // FULL DECODE BENCHMARK DATA
  // simpan data waktu proses decode
  final List<int> fullDecodeCipherLengths = [];
  final List<double> fullDecodeLsbExtractionTimes = [];
  final List<double> fullDecodePayloadParsingTimes = [];
  final List<double> fullDecodeDecryptionTimes = [];
  final List<double> fullDecodeTotalTimes = [];

  // cek apakah error berasal dari struktur payload
  bool _isPayloadStructureFailure({
    required Object error,
  }) {
    final errorText = error.toString();

    if (errorText.contains("NO_HIDDEN_MESSAGE") ||
        errorText.contains("INVALID_CIPHERTEXT") ||
        errorText.contains("CORRUPTED_DATA")) {
      return true;
    }

    return false;
  }

  // tentukan judul error
  String _payloadFailureTitle({
    required Object error,
  }) {
    final errorText = error.toString();

    if (errorText.contains("NO_HIDDEN_MESSAGE") ||
        errorText.contains("INVALID_CIPHERTEXT")) {
      return "PAYLOAD INVALID";
    }

    if (errorText.contains("CORRUPTED_DATA")) {
      return "PAYLOAD CORRUPTED";
    }

    return "PAYLOAD CORRUPTED";
  }

  // tentukan detail error
  String _payloadErrorDetail({
    required Object error,
  }) {
    final errorText = error.toString();

    if (errorText.contains("NO_HIDDEN_MESSAGE") ||
        errorText.contains("INVALID_CIPHERTEXT")) {
      return "Payload structure invalid";
    }

    if (errorText.contains("CORRUPTED_DATA")) {
      return "Payload data corrupted";
    }

    return "Payload data corrupted";
  }

  // tampilkan log jika dekripsi berhasil
  void _printAuthorizedAccessLog({
    required String key,
    required String decryptedMessage,
  }) {
    print("");
    print("[AUTHORIZED ACCESS]");
    print("");
    print("Input key: $key");
    print("");
    print("Poly1305 verification: VALID");
    print("ChaCha20 decryption: SUCCESS");
    print("");
    print("Recovered message:");
    print(decryptedMessage);
    print("");
  }

  // tampilkan log jika dekripsi gagal
  void _printUnauthorizedDecryptionLog({
    required String key,
  }) {
    print("");
    print("[UNAUTHORIZED DECRYPTION ATTEMPT]");
    print("");
    print("Input key: $key");
    print("");
    print("Poly1305 verification: FAILED");
    print("ChaCha20 decryption: ABORTED");
    print("");
    print("Access denied.");
    print("");
  }

  // tampilkan log jika key kosong
  void _printEmptyKeyLog() {
    print("");
    print("[DECRYPTION ERROR]");
    print("");
    print("Secret key is empty");
    print("Verification failed");
    print("");
    print("Access denied.");
    print("");
  }

  // tampilkan log saat dekripsi dikunci
  void _printDecryptionLockedLog({
    required Duration remaining,
  }) {
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;

    print("");
    print("[DECRYPTION LOCKED]");
    print("");
    print("Too many failed decryption attempts.");
    print("ChaCha20 decryption: BLOCKED");
    print("Poly1305 verification: SKIPPED");
    print("");
    print(
      "Try again in $minutes minute(s) and $seconds second(s).",
    );
    print("");
  }

  // tampilkan jumlah percobaan gagal
  void _printAttemptStatusLog({
    required int failedAttempts,
  }) {
    print("");
    print("[DECRYPTION ATTEMPT STATUS]");
    print("");
    print("Failed attempts: $failedAttempts");
    print("");
  }

  // tampilkan log jika ekstraksi berhasil
  void _printImageAttackSuccessLog({
    required int lsbExtractionMs,
    required int totalProcessingMs,
  }) {
    print("");
    print("========== EXTRACTION SESSION ==========");
    print("LSB extraction duration : $lsbExtractionMs ms");
    print("");
    print("---------- PAYLOAD VALID ----------");
    print("Poly1305 verification : VALID");
    print("ChaCha20 decryption   : SUCCESS");
    print("");
    print("Extraction status     : SUCCESS");
    print("Total processing time : $totalProcessingMs ms");
    print("========================================");
  }

  // tampilkan log jika payload rusak atau tidak valid
  void _printImageAttackFailureLog({
    required Object error,
    required int lsbExtractionMs,
    required int totalProcessingMs,
  }) {
    print("");
    print("========== EXTRACTION SESSION ==========");
    print("LSB extraction duration : $lsbExtractionMs ms");
    print("");
    print("---------- ${_payloadFailureTitle(error: error)} ----------");
    print("Error detail          : ${_payloadErrorDetail(error: error)}");
    print("Poly1305 verification : FAILED");
    print("ChaCha20 decryption   : ABORTED");
    print("");
    print("Extraction status     : REJECTED");
    print("Total processing time : $totalProcessingMs ms");
    print("========================================");
  }

  // tampilkan detail saat autentikasi gagal
  void _printCryptographicSecurityLog({
    required String exceptionString,
  }) {
    print("");
    print("===== EXTRACTION FAILED =====");
    print("Cryptographic Layer: AEAD Decryption Process Stopped");
    print("Underlaying Exception: $exceptionString");
    print("------------------------------------------------");

    print("Payload Format : [Length:4][Nonce:12][Tag/MAC:16][Ciphertext:N]");

    print("------------------------------------------------");

    print("===== AUTHENTICATION FAILED =====");
    print("Extracted Payload Structure : Length + Nonce + MAC + Ciphertext");
    print("Verification Input : Nonce + MAC + Ciphertext");
    print("Cryptographic Result: Poly1305 Authentication Failed");
    print("Final Status       : Message Rejected");
    print("Plaintext Status   : BLOCKED/not generated");
    print("========================================================");
  }

  // pilih gambar stego dari galeri
  Future<void> pickImage() async {
    final picker = ImagePicker();

    final image = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image != null) {
      // COPY PICKED IMAGE
      // salin gambar ke temporary agar path lebih stabil
      final bytes =
          await image.readAsBytes();

      final tempDirectory =
          await getTemporaryDirectory();

      final savedImage = File(
        "${tempDirectory.path}/decode_stego_${DateTime.now().millisecondsSinceEpoch}.png",
      );

      await savedImage.writeAsBytes(
        bytes,
      );

      setState(() {
        selectedImage =
            savedImage;
      });
    }
  }

  // ekstraksi payload dan dekripsi pesan
  Future<void> extractMessage() async {
    // GET KEY
    // ambil key dari input user
    final key = keyController.text.trim();

    // VALIDASI IMAGE
    // pastikan gambar sudah dipilih
    if (selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Pilih gambar terlebih dahulu",
          ),
        ),
      );

      return;
    }

    // cek apakah dekripsi sedang dikunci
    final isLocked =
        await _attemptService.isLocked();

    if (isLocked) {
      final remaining =
          await _attemptService.getRemainingLockDuration();

      _printDecryptionLockedLog(
        remaining: remaining,
      );

      setState(() {
        outputMessage =
            "";
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Terlalu banyak percobaan gagal. Coba lagi dalam "
            "${remaining.inMinutes} menit ${remaining.inSeconds % 60} detik.",
          ),
        ),
      );

      return;
    }

    // VALIDASI KEY
    // pastikan key tidak kosong
    if (key.isEmpty) {
      _printEmptyKeyLog();

      setState(() {
        outputMessage =
            "";
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Masukkan secret key terlebih dahulu.",
          ),
        ),
      );

      return;
    }

    // TOTAL START
    // mulai hitung total waktu decode
    final totalStart = DateTime.now();

    int cipherLength = 0;
    int lsbExtractionMs = 0;
    double payloadParsingMs = 0;
    double decryptionMs = 0;

    // CRYPTO FLAG
    // penanda apakah sudah masuk tahap verifikasi kriptografi
    bool reachedCryptoVerification = false;

    try {
      // START LOADING
      // reset output dan tampilkan loading
      setState(() {
        isLoading = true;

        outputMessage = "";

      });

      // LSB EXTRACT
      // ambil payload dari gambar stego
      final extractedData =
          await stegoService.extractData(
        imageFile: selectedImage!,
      );

      lsbExtractionMs =
          stegoService.lastExtractLsbExtractionTime.round();

      // PAYLOAD PARSING START
      // mulai hitung waktu parsing payload
      final parsingStart =
          DateTime.now();

      // MINIMUM PAYLOAD
      // payload minimal berisi length, nonce, dan MAC
      if (extractedData.length < 32) {
        throw Exception(
          "NO_HIDDEN_MESSAGE",
        );
      }

      // READ CIPHER LENGTH
      // ambil 4 byte pertama sebagai panjang ciphertext
      cipherLength =
          (extractedData[0] << 24) |
          (extractedData[1] << 16) |
          (extractedData[2] << 8) |
          extractedData[3];

      // CEK CIPHER LENGTH
      // pastikan panjang ciphertext valid
      if (cipherLength <= 0) {
        throw Exception(
          "INVALID_CIPHERTEXT",
        );
      }

      // CEK PAYLOAD LENGTH
      // pastikan data cukup sesuai panjang ciphertext
      if (32 + cipherLength >
          extractedData.length) {
        throw Exception(
          "CORRUPTED_DATA",
        );
      }

      // PARSE NONCE
      // ambil nonce index 4 sampai 15
      final nonce =
          extractedData.sublist(4, 16);

      // PARSE MAC
      // ambil MAC index 16 sampai 31
      final mac =
          extractedData.sublist(16, 32);

      // PARSE CIPHERTEXT
      // ambil ciphertext mulai index 32
      final cipherText =
          extractedData.sublist(
        32,
        32 + cipherLength,
      );

      // PAYLOAD PARSING TIME
      // hitung waktu parsing payload
      payloadParsingMs =
          DateTime.now()
              .difference(parsingStart)
              .inMicroseconds /
          1000;

      print(
        "[METRIC] Payload parsing time: "
        "${payloadParsingMs.toStringAsFixed(2)} ms",
      );

      // PRINT EXTRACT DATA
      // tampilkan hasil parsing payload
      print("========== EXTRACT ==========");

      print("Cipher Length:");
      print(cipherLength);

      print("Nonce:");
      print(nonce);

      print("MAC:");
      print(mac);

      print("Ciphertext:");
      print(cipherText);

      // DECRYPT START
      // mulai hitung waktu dekripsi
      final decryptStart =
          DateTime.now();

      reachedCryptoVerification = true;

      // DECRYPT MESSAGE
      // verifikasi MAC dan dekripsi ciphertext
      final decryptedMessage =
          await cryptoService.decryptMessage(
        cipherText: cipherText,
        nonce: nonce,
        mac: mac,
        key: key,
      );

      // DECRYPTION TIME
      // hitung waktu dekripsi dan verifikasi
      decryptionMs =
          DateTime.now()
              .difference(decryptStart)
              .inMicroseconds /
          1000;

      print(
        "[METRIC] ChaCha20-Poly1305 decrypt/verify time: "
        "${decryptionMs.toStringAsFixed(2)} ms",
      );

      // tampilkan hasil dekripsi
      print("========== DECRYPT ==========");

      print(decryptedMessage);

      // TOTAL PROCESSING TIME
      // hitung total waktu decode penuh
      final totalProcessingMs =
          DateTime.now()
              .difference(totalStart)
              .inMilliseconds;

      // SAVE FULL BENCHMARK DATA
      // simpan data untuk median 5 run
      fullDecodeCipherLengths.add(
        cipherLength,
      );

      fullDecodeLsbExtractionTimes.add(
        stegoService.lastExtractLsbExtractionTime,
      );

      fullDecodePayloadParsingTimes.add(
        payloadParsingMs,
      );

      fullDecodeDecryptionTimes.add(
        decryptionMs,
      );

      fullDecodeTotalTimes.add(
        totalProcessingMs.toDouble(),
      );

      // tampilkan benchmark decode lengkap
      print("");
      print("=== FULL DECODE BENCHMARK ===");
      print("Run ke              : ${fullDecodeTotalTimes.length}");
      print("Cipher length       : $cipherLength byte");
      print("LSB extraction      : ${stegoService.lastExtractLsbExtractionTime.toStringAsFixed(2)} ms");
      print("Payload parsing     : ${payloadParsingMs.toStringAsFixed(2)} ms");
      print("Decrypt/verify      : ${decryptionMs.toStringAsFixed(2)} ms");
      print("Total extract full  : $totalProcessingMs ms");
      print("Status              : SUCCESS");
      print("=============================");
      print("");

      // tampilkan median setiap 5 kali decode
      if (fullDecodeTotalTimes.length % 5 == 0) {
        print("");
        print("=== MEDIAN FULL DECODE BENCHMARK 5 RUN ===");
        print("Cipher length       : ${_medianInt(fullDecodeCipherLengths).toStringAsFixed(2)} byte");
        print("LSB extraction      : ${_medianDouble(fullDecodeLsbExtractionTimes).toStringAsFixed(2)} ms");
        print("Payload parsing     : ${_medianDouble(fullDecodePayloadParsingTimes).toStringAsFixed(2)} ms");
        print("Decrypt/verify      : ${_medianDouble(fullDecodeDecryptionTimes).toStringAsFixed(2)} ms");
        print("Total extract full  : ${_medianDouble(fullDecodeTotalTimes).toStringAsFixed(2)} ms");
        print("Status              : SUCCESS");
        print("==========================================");
        print("");

        // kosongkan data setelah median tampil
        fullDecodeCipherLengths.clear();

        fullDecodeLsbExtractionTimes.clear();

        fullDecodePayloadParsingTimes.clear();

        fullDecodeDecryptionTimes.clear();

        fullDecodeTotalTimes.clear();
      }

      // hapus percobaan gagal jika sukses
      await _attemptService.resetAttempts();

      _printAuthorizedAccessLog(
        key: key,
        decryptedMessage: decryptedMessage,
      );

      _printImageAttackSuccessLog(
        lsbExtractionMs: lsbExtractionMs,
        totalProcessingMs: totalProcessingMs,
      );

      if (!mounted) return;

      // UPDATE OUTPUT
      // tampilkan pesan hasil dekripsi
      setState(() {
        outputMessage =
            decryptedMessage;
      });

      keyController.clear();
    } catch (e) {
      // CEK FAILURE
      // cek apakah gagal karena struktur payload
      final isPayloadStructureFailure =
          _isPayloadStructureFailure(
        error: e,
      );

      // CEK KEY FAILURE
      // key salah tetap dihitung jika sudah masuk verifikasi crypto
      final shouldCountAsKeyFailure =
          reachedCryptoVerification &&
          !isPayloadStructureFailure;

      // REGISTER FAILED ATTEMPT
      // catat gagal jika disebabkan key atau autentikasi MAC
      if (shouldCountAsKeyFailure) {
        await _attemptService.registerFailedAttempt();
      }

      final failedAttempts =
          await _attemptService.getFailedAttempts();

      _printAttemptStatusLog(
        failedAttempts: failedAttempts,
      );

      print(e);

      // TOTAL FAILED TIME
      // hitung total waktu sampai gagal
      final totalProcessingMs =
          DateTime.now()
              .difference(totalStart)
              .inMilliseconds;

      // tampilkan benchmark decode gagal
      print("");
      print("=== FULL DECODE BENCHMARK ===");
      print("Cipher length       : $cipherLength byte");
      print("LSB extraction      : $lsbExtractionMs ms");
      print("Payload parsing     : ${payloadParsingMs.toStringAsFixed(2)} ms");
      print("Decrypt/verify      : ${decryptionMs.toStringAsFixed(2)} ms");
      print("Total extract full  : $totalProcessingMs ms");
      print("Status              : FAILED");
      print("=============================");
      print("");

      _printUnauthorizedDecryptionLog(
        key: key,
      );

      _printImageAttackFailureLog(
        error: e,
        lsbExtractionMs: lsbExtractionMs,
        totalProcessingMs: totalProcessingMs,
      );

      _printCryptographicSecurityLog(
        exceptionString: e.toString(),
      );

      // CEK LOCK AFTER FAILURE
      // cek apakah gagal ini membuat dekripsi terkunci
      final lockedAfterFailure =
          await _attemptService.isLocked();

      if (lockedAfterFailure) {
        final remaining =
            await _attemptService.getRemainingLockDuration();

        _printDecryptionLockedLog(
          remaining: remaining,
        );
      }

      setState(() {
        outputMessage =
            "";
      });

      if (!mounted) return;

      // tampilkan pesan gagal ke user
      if (lockedAfterFailure) {
        final remaining =
            await _attemptService.getRemainingLockDuration();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Percobaan gagal ke-$failedAttempts. Akses dikunci selama "
              "${remaining.inMinutes} menit ${remaining.inSeconds % 60} detik.",
            ),
          ),
        );
      } else if (shouldCountAsKeyFailure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Percobaan gagal ke-$failedAttempts. Validasi keamanan sistem tidak terpenuhi.",
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Validasi keamanan sistem tidak terpenuhi.",
            ),
          ),
        );
      }
    } finally {
      // STOP LOADING
      // hentikan indikator loading
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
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

  @override
  void dispose() {
    // DISPOSE CONTROLLER
    // hapus controller agar tidak memory leak
    keyController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // warna latar halaman decode
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
      ),

      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              const SizedBox(height: 30),

              // label pilih gambar
              const Text(
                "Pilih Gambar",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              // IMAGE PICKER
              // area pilih dan preview gambar stego
              GestureDetector(
                onTap: pickImage,
                child: Container(
                  width: 180,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    borderRadius:
                        BorderRadius.circular(16),
                  ),
                  child: selectedImage == null
                      ? const Column(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.camera_alt_outlined,
                            ),
                            SizedBox(height: 10),
                            Text("Select Stego Image"),
                          ],
                        )
                      : ClipRRect(
                          borderRadius:
                              BorderRadius.circular(16),
                          child: Image.file(
                            selectedImage!,
                            fit: BoxFit.cover,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 30),

              // label input key
              const Text(
                "Input Key",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              // KEY FIELD
              // input key untuk dekripsi
              CustomTextField(
                controller: keyController,
                hint: "********",
                obscure: true,
              ),

              const SizedBox(height: 40),

              // EXTRACT BUTTON
              // tampilkan loading/tombol ekstraksi
              isLoading
                  ? const CircularProgressIndicator()
                  : CustomButton(
                      text: "Extract Message",
                      onPressed: extractMessage,
                    ),

              const SizedBox(height: 40),

              const Divider(
                indent: 40,
                endIndent: 40,
              ),

              const SizedBox(height: 20),

              // label hasil pesan
              const Text(
                "Output Message",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              // tampilkan pesan hasil dekripsi
              Container(
                width: 260,
                height: 140,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius:
                      BorderRadius.circular(16),
                ),
                alignment: Alignment.topLeft,
                child: SingleChildScrollView(
                  child: Text(
                    outputMessage.isEmpty
                        ? "Belum ada pesan"
                        : outputMessage,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // salin pesan jika hasil tidak kosong
              if (outputMessage.isNotEmpty)
                CustomButton(
                  text: "Copy Message",
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(
                        text: outputMessage,
                      ),
                    );

                    ScaffoldMessenger.of(context)
                        .showSnackBar(
                      const SnackBar(
                        content: Text(
                          "Pesan berhasil disalin",
                        ),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}