import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/colors.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_textfield.dart';

import '../services/crypto_service.dart';
import '../services/secure_storage_service.dart';
import '../services/stego_service.dart';

import 'result_screen.dart';

class EncodeScreen extends StatefulWidget {
  const EncodeScreen({super.key});

  @override
  State<EncodeScreen> createState() => _EncodeScreenState();
}

class _EncodeScreenState extends State<EncodeScreen> {
  // TEXT CONTROLLER
  // ambil input pesan dari user
  final TextEditingController messageController =
      TextEditingController();

  // KEY CONTROLLER
  // ambil input key dari user
  final TextEditingController keyController =
      TextEditingController();

  // service untuk enkripsi ChaCha20-Poly1305
  final cryptoService = CryptoService();

  // service untuk menyimpan key secara aman
  final secureStorage = SecureStorageService();

  // service untuk proses embedding LSB
  final stegoService = StegoService();

  // menyimpan gambar cover yang dipilih
  File? selectedImage;

  // penanda proses sedang berjalan
  bool isLoading = false;

  // FULL ENCODE BENCHMARK DATA
  // simpan data waktu proses encode
  final List<int> fullPayloadLengths = [];
  final List<double> fullLoadCoverTimes = [];
  final List<double> fullLsbEmbeddingTimes = [];
  final List<double> fullSaveStegoTimes = [];
  final List<double> fullEncryptionTimes = [];
  final List<double> fullPayloadBuildTimes = [];
  final List<double> fullTotalEmbedTimes = [];

  // pilih gambar dari galeri
  Future<void> pickImage() async {
    final picker = ImagePicker();

    final image = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image != null) {
      // baca byte gambar yang dipilih
      final bytes =
          await image.readAsBytes();

      // ambil folder sementara aplikasi
      final directory =
          await getTemporaryDirectory();

      // salin gambar ke file temporary
      final savedImage = File(
        "${directory.path}/cryptixel_cover_${DateTime.now().millisecondsSinceEpoch}.png",
      );

      await savedImage.writeAsBytes(bytes);

      // tampilkan gambar yang dipilih
      setState(() {
        selectedImage = savedImage;
      });

      // tampilkan lokasi gambar yang dipilih
      print("Selected image copied to:");
      print(savedImage.path);
    }
  }

  // enkripsi pesan dan sisipkan ke gambar
  Future<void> encryptMessage() async {
    // GET INPUT
    // ambil pesan dan key dari text field
    final message =
        messageController.text.trim();

    final key =
        keyController.text.trim();

    // VALIDASI INPUT
    // pastikan pesan, key, dan gambar sudah diisi
    if (message.isEmpty ||
        key.isEmpty ||
        selectedImage == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Lengkapi semua data terlebih dahulu",
          ),
        ),
      );

      return;
    }

    try {
      // tampilkan indikator loading
      setState(() {
        isLoading = true;
      });

      // FULL ENCODE START
      // mulai hitung total proses encode lengkap
      final totalFullEmbedStart =
          DateTime.now();

      // simpan key ke secure storage
      await secureStorage.saveKey(key);

      // ENCRYPTION START
      // mulai hitung waktu enkripsi
      final encryptionStart =
          DateTime.now();

      // ENCRYPT DATA
      // enkripsi pesan menjadi ciphertext, nonce, dan MAC
      final encryptedData =
          await cryptoService.encryptMessage(
        message: message,
        key: key,
      );

      // ENCRYPTION TIME
      // hitung waktu enkripsi
      final encryptionTime =
          DateTime.now()
                  .difference(encryptionStart)
                  .inMicroseconds /
              1000;

      print(
        "[METRIC] ChaCha20-Poly1305 encryption time: "
        "${encryptionTime.toStringAsFixed(2)} ms",
      );

      // tampilkan hasil enkripsi di terminal
      print("========== ENCRYPT ==========");

      print("Ciphertext:");
      print(encryptedData['cipherText']);

      print("Nonce:");
      print(encryptedData['nonce']);

      print("MAC:");
      print(encryptedData['mac']);

      // mulai hitung waktu pembuatan payload
      final payloadBuildStart =
          DateTime.now();

      // ambil ciphertext, nonce, dan MAC
      final cipherText =
          encryptedData['cipherText']
              as List<int>;

      final nonce =
          encryptedData['nonce']
              as List<int>;

      final mac =
          encryptedData['mac']
              as List<int>;

      // LENGTH HEADER
      // siapkan 4 byte untuk panjang ciphertext
      final lengthBytes = Uint8List(4);

      final cipherLength =
          cipherText.length;

      // BIG ENDIAN LENGTH
      // simpan panjang ciphertext ke 4 byte
      lengthBytes[0] =
          (cipherLength >> 24) & 0xFF;

      lengthBytes[1] =
          (cipherLength >> 16) & 0xFF;

      lengthBytes[2] =
          (cipherLength >> 8) & 0xFF;

      lengthBytes[3] =
          cipherLength & 0xFF;

      // COMBINED PAYLOAD
      // gabungkan length, nonce, MAC, dan ciphertext
      final combinedData =
          Uint8List.fromList([
        ...lengthBytes,
        ...nonce,
        ...mac,
        ...cipherText,
      ]);

      // PAYLOAD BUILD TIME
      // hitung waktu pembuatan payload
      final payloadBuildTime =
          DateTime.now()
                  .difference(payloadBuildStart)
                  .inMicroseconds /
              1000;

      print(
        "[METRIC] Payload build time: "
        "${payloadBuildTime.toStringAsFixed(2)} ms",
      );

      print(
        "[METRIC] Payload length: "
        "${combinedData.length} byte",
      );

      // tampilkan payload gabungan
      print("========== COMBINED ==========");

      print(combinedData);

      // LSB EMBEDDING
      // sisipkan payload ke dalam gambar
      final stegoImage =
          await stegoService.embedData(
        imageFile: selectedImage!,
        secretData: combinedData,
      );

      // FULL ENCODE TIME
      // hitung total waktu enkripsi sampai embedding selesai
      final totalFullEmbedTime =
          DateTime.now()
                  .difference(totalFullEmbedStart)
                  .inMicroseconds /
              1000;

      // SAVE FULL BENCHMARK DATA
      // simpan data untuk median 5 run
      fullPayloadLengths.add(combinedData.length);

      fullLoadCoverTimes.add(
        stegoService.lastEmbedLoadCoverTime,
      );

      fullLsbEmbeddingTimes.add(
        stegoService.lastEmbedLsbEmbeddingTime,
      );

      fullSaveStegoTimes.add(
        stegoService.lastEmbedSaveStegoTime,
      );

      fullEncryptionTimes.add(encryptionTime);

      fullPayloadBuildTimes.add(payloadBuildTime);

      fullTotalEmbedTimes.add(totalFullEmbedTime);

      // tampilkan benchmark proses encode lengkap
      print("");
      print("=== FULL ENCODE BENCHMARK ===");
      print("Plaintext length     : ${message.length} chars");
      print("Payload length       : ${combinedData.length} byte");
      print("Load cover           : ${stegoService.lastEmbedLoadCoverTime.toStringAsFixed(2)} ms");
      print("LSB embedding        : ${stegoService.lastEmbedLsbEmbeddingTime.toStringAsFixed(2)} ms");
      print("Save stego           : ${stegoService.lastEmbedSaveStegoTime.toStringAsFixed(2)} ms");
      print("Encryption time      : ${encryptionTime.toStringAsFixed(2)} ms");
      print("Payload build time   : ${payloadBuildTime.toStringAsFixed(2)} ms");
      print("Total embed full     : ${totalFullEmbedTime.toStringAsFixed(2)} ms");
      print("=============================");
      print("");

      // tampilkan median setiap 5 kali encode
      if (fullTotalEmbedTimes.length % 5 == 0) {
        print("");
        print("=== MEDIAN FULL ENCODE BENCHMARK 5 RUN ===");
        print("Payload length      : ${_medianInt(fullPayloadLengths).toStringAsFixed(2)} byte");
        print("Load cover          : ${_medianDouble(fullLoadCoverTimes).toStringAsFixed(2)} ms");
        print("LSB embedding       : ${_medianDouble(fullLsbEmbeddingTimes).toStringAsFixed(2)} ms");
        print("Save stego          : ${_medianDouble(fullSaveStegoTimes).toStringAsFixed(2)} ms");
        print("Encryption          : ${_medianDouble(fullEncryptionTimes).toStringAsFixed(2)} ms");
        print("Payload build       : ${_medianDouble(fullPayloadBuildTimes).toStringAsFixed(2)} ms");
        print("Total embed         : ${_medianDouble(fullTotalEmbedTimes).toStringAsFixed(2)} ms");
        print("==========================================");
        print("");

        // kosongkan data setelah median ditampilkan
        fullPayloadLengths.clear();
        fullLoadCoverTimes.clear();
        fullLsbEmbeddingTimes.clear();
        fullSaveStegoTimes.clear();
        fullEncryptionTimes.clear();
        fullPayloadBuildTimes.clear();
        fullTotalEmbedTimes.clear();
      }

      if (!mounted) return;

      // kosongkan input setelah proses berhasil
      messageController.clear();

      keyController.clear();

      setState(() {
        selectedImage = null;
      });

      // buka halaman hasil stego image
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            imageFile: stegoImage,
          ),
        ),
      );
    } catch (e) {
      // ERROR HANDLING
      // tampilkan error jika proses gagal
      print(e);

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            "Error: $e",
          ),
        ),
      );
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
    messageController.dispose();

    keyController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // warna latar halaman encode
      backgroundColor:
          AppColors.background,

      appBar: AppBar(
        backgroundColor:
            AppColors.background,

        elevation: 0,
      ),

      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              const SizedBox(height: 40),

              // MESSAGE LABEL
              // label input pesan
              const Text(
                "Input Pesan",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              // MESSAGE FIELD
              // input pesan plaintext
              CustomTextField(
                controller:
                    messageController,

                hint: "Hello World...",
              ),

              const SizedBox(height: 30),

              // KEY LABEL
              // label input key
              const Text(
                "Input Key",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              // KEY FIELD
              // input key rahasia
              CustomTextField(
                controller:
                    keyController,

                hint: "********",

                obscure: true,
              ),

              const SizedBox(height: 40),

              // IMAGE LABEL
              // label pilih gambar
              const Text(
                "Pilih Gambar",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              // IMAGE PICKER
              // area untuk memilih dan preview gambar
              GestureDetector(
                onTap: pickImage,

                child: Container(
                  width: 180,
                  height: 100,

                  decoration:
                      BoxDecoration(
                    color:
                        AppColors.secondary,

                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),
                  ),

                  child:
                      selectedImage == null
                          ? const Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.camera_alt_outlined,
                                ),
                                SizedBox(
                                  height: 10,
                                ),
                                Text(
                                  "Select Image",
                                ),
                              ],
                            )
                          : ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(
                                16,
                              ),
                              child: Image.file(
                                selectedImage!,
                                fit:
                                    BoxFit.cover,
                              ),
                            ),
                ),
              ),

              const SizedBox(height: 40),

              // SUBMIT BUTTON
              // tampilkan loading atau tombol proses
              isLoading
                  ? const CircularProgressIndicator()
                  : CustomButton(
                      text:
                          "Encrypt & Embed",
                      onPressed:
                          encryptMessage,
                    ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}