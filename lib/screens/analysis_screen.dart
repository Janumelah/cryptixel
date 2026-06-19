import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/analysis_service.dart';
import '../services/pure_lsb_service.dart';
import '../services/payload_capacity_service.dart';
import '../services/mar_service.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() =>
      _AnalysisScreenState();
}

class _AnalysisScreenState
    extends State<AnalysisScreen> {
  // service untuk menghitung MSE dan PSNR
  final analysisService =
      AnalysisService();

  // service untuk pengujian LSB tanpa enkripsi
  final pureLsbService =
      PureLsbService();

  // service untuk menghitung kapasitas payload
  final payloadCapacityService =
      PayloadCapacityService();

  // service untuk menghitung Message Accuracy Rate
  final marService =
      MarService();

  // PURE MESSAGE CONTROLLER
  // input pesan untuk pengujian Pure LSB
  final TextEditingController
      pureMessageController =
      TextEditingController();

  // CAPACITY MESSAGE CONTROLLER
  // input pesan untuk analisis kapasitas
  final TextEditingController
      capacityMessageController =
      TextEditingController();

  // ORIGINAL MESSAGE CONTROLLER
  // input pesan asli untuk MAR
  final TextEditingController
      originalMessageController =
      TextEditingController();

  // RECOVERED MESSAGE CONTROLLER
  // input pesan hasil ekstraksi untuk MAR
  final TextEditingController
      recoveredMessageController =
      TextEditingController();

  // menyimpan gambar asli
  File? originalImage;

  // menyimpan gambar stego
  File? stegoImage;

  // menyimpan hasil gambar Pure LSB
  File? pureLsbOutputImage;

  // menyimpan hasil MSE dan PSNR
  Map<String, dynamic>? result;

  // menyimpan hasil kapasitas payload
  Map<String, dynamic>? capacityResult;

  // menyimpan hasil MAR
  Map<String, dynamic>? marResult;

  // menyimpan pesan hasil decode Pure LSB
  String pureLsbDecodedMessage = "";

  // menyimpan hasil benchmark terakhir
  String benchmarkResult = "";

  // LOADING STATE
  // penanda proses sedang berjalan
  bool isLoading = false;

  // pilih gambar asli dari galeri
  Future<void> pickOriginalImage() async {
    final picker = ImagePicker();

    final image =
        await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image != null) {
      setState(() {
        originalImage =
            File(image.path);
      });
    }
  }

  // pilih gambar stego dari galeri
  Future<void> pickStegoImage() async {
    final picker = ImagePicker();

    final image =
        await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image != null) {
      setState(() {
        stegoImage =
            File(image.path);
      });
    }
  }

  // simpan gambar Pure LSB ke folder Download
  Future<void> savePureLsbToDownload() async {
    if (pureLsbOutputImage == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Belum ada Pure LSB image untuk disimpan",
          ),
        ),
      );

      return;
    }

    try {
      // siapkan folder penyimpanan Cryptixel
      final directory = Directory(
        "/storage/emulated/0/Download/Cryptixel",
      );

      if (!await directory.exists()) {
        await directory.create(
          recursive: true,
        );
      }

      // buat nama file output
      final outputPath =
          "${directory.path}/saved_pure_lsb_${DateTime.now().millisecondsSinceEpoch}.png";

      await pureLsbOutputImage!
          .copy(outputPath);

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            "Pure LSB image berhasil disimpan:\n$outputPath",
          ),
        ),
      );

      // tampilkan log penyimpanan manual
      print("");
      print("========== PURE LSB MANUAL SAVE ==========");
      print("Saved file : $outputPath");
      print("Status     : SUCCESS");
      print("==========================================");
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text("$e"),
        ),
      );
    }
  }

  // ANALYZE IMAGE
  // hitung kualitas citra dengan MSE dan PSNR
  Future<void> analyze() async {
    if (originalImage == null ||
        stegoImage == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Pilih kedua gambar",
          ),
        ),
      );

      return;
    }

    try {
      setState(() {
        isLoading = true;
      });

      // mulai hitung waktu analisis
      final start =
          DateTime.now();

      final analysisResult =
          await analysisService
              .analyzeImages(
        originalImage:
            originalImage!,
        stegoImage:
            stegoImage!,
      );

      // hitung durasi analisis
      final duration =
          DateTime.now()
              .difference(start)
              .inMilliseconds;

      setState(() {
        result =
            analysisResult;

        benchmarkResult =
            "PSNR & MSE Analysis Time: $duration ms";
      });

      // tampilkan hasil MSE dan PSNR di terminal
      print("========== ANALYSIS ==========");
      print("MSE: ${result!['mse']}");
      print("PSNR: ${result!['psnr']}");
      print("Resolution: ${result!['resolution']}");
      print("Size: ${result!['sizeMB']} MB");
      print("Processing Time: $duration ms");
      print("==============================");
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text("$e"),
        ),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // PURE LSB ENCODE
  // sisipkan pesan langsung menggunakan LSB
  Future<void> pureLsbEncode() async {
    if (originalImage == null ||
        pureMessageController.text
            .trim()
            .isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Pilih original image dan isi pesan",
          ),
        ),
      );

      return;
    }

    try {
      setState(() {
        isLoading = true;
      });

      // mulai hitung waktu encode Pure LSB
      final start =
          DateTime.now();

      final output =
          await pureLsbService.embedMessage(
        imageFile:
            originalImage!,
        message:
            pureMessageController.text.trim(),
      );

      // hitung durasi encode Pure LSB
      final duration =
          DateTime.now()
              .difference(start)
              .inMilliseconds;

      setState(() {
        pureLsbOutputImage =
            output;

        stegoImage =
            output;

        benchmarkResult =
            "Pure LSB Encode Time: $duration ms";
      });

      // tampilkan benchmark Pure LSB encode
      print("");
      print("========== PURE LSB BENCHMARK ==========");
      print("Operation : Pure LSB Encode");
      print("Time      : $duration ms");
      print("Output    : ${output.path}");
      print("========================================");

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Pure LSB stego image berhasil dibuat",
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text("$e"),
        ),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // PURE LSB DECODE
  // ekstraksi pesan dari gambar Pure LSB
  Future<void> pureLsbDecode() async {
    if (stegoImage == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Pilih stego image terlebih dahulu",
          ),
        ),
      );

      return;
    }

    try {
      setState(() {
        isLoading = true;
      });

      // mulai hitung waktu decode Pure LSB
      final start =
          DateTime.now();

      final message =
          await pureLsbService.extractMessage(
        imageFile:
            stegoImage!,
      );

      // hitung durasi decode Pure LSB
      final duration =
          DateTime.now()
              .difference(start)
              .inMilliseconds;

      setState(() {
        pureLsbDecodedMessage =
            message;

        recoveredMessageController.text =
            message;

        benchmarkResult =
            "Pure LSB Decode Time: $duration ms";
      });

      // tampilkan benchmark Pure LSB decode
      print("");
      print("========== PURE LSB BENCHMARK ==========");
      print("Operation : Pure LSB Decode");
      print("Time      : $duration ms");
      print("Message   : $message");
      print("========================================");
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text("$e"),
        ),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // hitung kapasitas payload pada gambar
  Future<void> analyzePayloadCapacity() async {
    if (originalImage == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Pilih original image terlebih dahulu",
          ),
        ),
      );

      return;
    }

    try {
      setState(() {
        isLoading = true;
      });

      // ambil panjang pesan untuk analisis kapasitas
      final messageLength =
          capacityMessageController.text
              .trim()
              .length;

      // mulai hitung waktu analisis kapasitas
      final start =
          DateTime.now();

      final capacity =
          await payloadCapacityService
              .analyzeCapacity(
        imageFile:
            originalImage!,
        messageLength:
            messageLength,
      );

      // hitung durasi analisis kapasitas
      final duration =
          DateTime.now()
              .difference(start)
              .inMilliseconds;

      setState(() {
        capacityResult =
            capacity;

        benchmarkResult =
            "Payload Capacity Analysis Time: $duration ms";
      });
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text("$e"),
        ),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // hitung Message Accuracy Rate
  void analyzeMAR() {
    final original =
        originalMessageController.text;

    final recovered =
        recoveredMessageController.text;

    if (original.isEmpty ||
        recovered.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            "Isi original dan recovered message",
          ),
        ),
      );

      return;
    }

    // mulai hitung waktu analisis MAR
    final start =
        DateTime.now();

    final mar =
        marService.analyzeMAR(
      originalMessage:
          original,
      recoveredMessage:
          recovered,
    );

    // hitung durasi analisis MAR
    final duration =
        DateTime.now()
            .difference(start)
            .inMilliseconds;

    setState(() {
      marResult =
          mar;

      benchmarkResult =
          "MAR Analysis Time: $duration ms";
    });
  }

  // widget untuk pilih dan preview gambar
  Widget imageBox({
    required String title,
    required File? image,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight:
                FontWeight.bold,
          ),
        ),

        const SizedBox(height: 10),

        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 180,
            height: 100,
            decoration: BoxDecoration(
              border: Border.all(),
              borderRadius:
                  BorderRadius.circular(
                16,
              ),
            ),
            child: image == null
                ? const Center(
                    child:
                        Text("Select Image"),
                  )
                : ClipRRect(
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),
                    child: Image.file(
                      image,
                      fit: BoxFit.cover,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  // widget input teks untuk analisis
  Widget inputBox({
    required TextEditingController controller,
    required String hint,
    int maxLines = 2,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 40,
      ),
      child: TextField(
        controller:
            controller,
        maxLines:
            maxLines,
        decoration:
            InputDecoration(
          border:
              const OutlineInputBorder(),
          hintText:
              hint,
        ),
      ),
    );
  }

  @override
  void dispose() {
    // DISPOSE CONTROLLERS
    // hapus controller agar tidak memory leak
    pureMessageController.dispose();
    capacityMessageController.dispose();
    originalMessageController.dispose();
    recoveredMessageController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // APP BAR
      // judul halaman analisis
      appBar: AppBar(
        title: const Text(
          "Analysis Screen",
        ),
      ),

      // BODY
      // konten halaman dapat discroll
      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              const SizedBox(height: 30),

              // PSNR MSE TITLE
              // judul bagian analisis kualitas citra
              const Text(
                "PSNR & MSE Analysis",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                  fontSize: 18,
                ),
              ),

              const SizedBox(height: 30),

              imageBox(
                title:
                    "Original Image",
                image:
                    originalImage,
                onTap:
                    pickOriginalImage,
              ),

              const SizedBox(height: 30),

              imageBox(
                title:
                    "Stego Image",
                image:
                    stegoImage,
                onTap:
                    pickStegoImage,
              ),

              const SizedBox(height: 40),

              // ANALYZE BUTTON
              // tombol analisis PSNR dan MSE
              isLoading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed:
                          analyze,
                      child: const Text(
                        "Analyze PSNR & MSE",
                      ),
                    ),

              const SizedBox(height: 30),

              // ANALYSIS RESULT UI
              // tampilkan hasil MSE dan PSNR
              if (result != null)
                Column(
                  children: [
                    Text(
                      "MSE: ${result!['mse']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "PSNR: ${result!['psnr']} dB",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Resolution: ${result!['resolution']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Size: ${result!['sizeMB']} MB",
                    ),
                  ],
                ),

              const SizedBox(height: 40),

              const Divider(
                indent: 40,
                endIndent: 40,
              ),

              const SizedBox(height: 30),

              // PURE LSB TITLE
              // judul bagian pengujian Pure LSB
              const Text(
                "Pure LSB Test",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                  fontSize: 18,
                ),
              ),

              const SizedBox(height: 20),

              inputBox(
                controller:
                    pureMessageController,
                hint:
                    "Masukkan pesan untuk Pure LSB",
                maxLines:
                    3,
              ),

              const SizedBox(height: 20),

              // PURE LSB ENCODE BUTTON
              // tombol encode Pure LSB
              ElevatedButton(
                onPressed:
                    isLoading
                        ? null
                        : pureLsbEncode,
                child: const Text(
                  "Pure LSB Encode",
                ),
              ),

              const SizedBox(height: 12),

              // PURE LSB DECODE BUTTON
              // tombol decode Pure LSB
              ElevatedButton(
                onPressed:
                    isLoading
                        ? null
                        : pureLsbDecode,
                child: const Text(
                  "Pure LSB Decode",
                ),
              ),

              const SizedBox(height: 12),

              // SAVE PURE LSB BUTTON
              // tombol simpan gambar Pure LSB
              ElevatedButton(
                onPressed:
                    pureLsbOutputImage == null
                        ? null
                        : savePureLsbToDownload,
                child: const Text(
                  "Save Pure LSB Image",
                ),
              ),

              const SizedBox(height: 30),

              // PURE LSB OUTPUT PATH
              // tampilkan path hasil Pure LSB
              if (pureLsbOutputImage != null)
                Text(
                  "Pure LSB Output:\n${pureLsbOutputImage!.path}",
                  textAlign:
                      TextAlign.center,
                ),

              const SizedBox(height: 20),

              // PURE LSB DECODE RESULT
              // tampilkan pesan hasil decode Pure LSB
              if (pureLsbDecodedMessage
                  .isNotEmpty)
                Container(
                  width: 280,
                  padding:
                      const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(),
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),
                  ),
                  child: Text(
                    "Decoded Message:\n$pureLsbDecodedMessage",
                  ),
                ),

              const SizedBox(height: 40),

              const Divider(
                indent: 40,
                endIndent: 40,
              ),

              const SizedBox(height: 30),

              // PAYLOAD CAPACITY TITLE
              // judul bagian analisis kapasitas payload
              const Text(
                "Payload Capacity",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                  fontSize: 18,
                ),
              ),

              const SizedBox(height: 20),

              inputBox(
                controller:
                    capacityMessageController,
                hint:
                    "Masukkan pesan untuk menghitung kapasitas",
                maxLines:
                    3,
              ),

              const SizedBox(height: 20),

              // PAYLOAD CAPACITY BUTTON
              // tombol analisis kapasitas payload
              ElevatedButton(
                onPressed:
                    isLoading
                        ? null
                        : analyzePayloadCapacity,
                child: const Text(
                  "Analyze Payload Capacity",
                ),
              ),

              const SizedBox(height: 20),

              // CAPACITY RESULT UI
              // tampilkan hasil kapasitas payload
              if (capacityResult != null)
                Column(
                  children: [
                    Text(
                      "Resolution: ${capacityResult!['resolution']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Capacity: ${capacityResult!['capacityBytes']} bytes",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Max Plaintext: ${capacityResult!['maxPlaintextBytes']} bytes",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Message Length: ${capacityResult!['messageLength']} bytes",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Usage: ${capacityResult!['usagePercent']}%",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Status: ${capacityResult!['isEnough'] ? 'ENOUGH' : 'NOT ENOUGH'}",
                    ),
                  ],
                ),

              const SizedBox(height: 40),

              const Divider(
                indent: 40,
                endIndent: 40,
              ),

              const SizedBox(height: 30),

              // MAR TITLE
              // judul bagian analisis MAR
              const Text(
                "MAR Analysis",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                  fontSize: 18,
                ),
              ),

              const SizedBox(height: 20),

              inputBox(
                controller:
                    originalMessageController,
                hint:
                    "Original Message",
                maxLines:
                    3,
              ),

              const SizedBox(height: 20),

              inputBox(
                controller:
                    recoveredMessageController,
                hint:
                    "Recovered Message",
                maxLines:
                    3,
              ),

              const SizedBox(height: 20),

              // MAR BUTTON
              // tombol analisis MAR
              ElevatedButton(
                onPressed:
                    analyzeMAR,
                child: const Text(
                  "Analyze MAR",
                ),
              ),

              const SizedBox(height: 20),

              // MAR RESULT UI
              // tampilkan hasil MAR tanpa edit distance
              if (marResult != null)
                Column(
                  children: [
                    Text(
                      "Original Length: ${marResult!['originalLength']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Recovered Length: ${marResult!['recoveredLength']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Correct Characters: ${marResult!['correctCharacters']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Total Characters: ${marResult!['totalCharacters']}",
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "MAR: ${marResult!['mar']}%",
                    ),
                  ],
                ),

              const SizedBox(height: 40),

              const Divider(
                indent: 40,
                endIndent: 40,
              ),

              const SizedBox(height: 30),

              // BENCHMARK TITLE
              // judul bagian benchmark
              const Text(
                "Benchmark",
                style: TextStyle(
                  fontWeight:
                      FontWeight.bold,
                  fontSize: 18,
                ),
              ),

              const SizedBox(height: 20),

              // BENCHMARK RESULT UI
              // tampilkan benchmark terakhir
              Text(
                benchmarkResult.isEmpty
                    ? "Belum ada benchmark"
                    : benchmarkResult,
                textAlign:
                    TextAlign.center,
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}