import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/payload_attack_service.dart';

class AttackTestScreen extends StatefulWidget {
  const AttackTestScreen({super.key});

  @override
  State<AttackTestScreen> createState() => _AttackTestScreenState();
}

class _AttackTestScreenState extends State<AttackTestScreen> {
  // service untuk membuat file hasil serangan
  final PayloadAttackService _attackService = PayloadAttackService();

  // menyimpan gambar stego yang dipilih
  File? _selectedImage;

  // LOADING STATE
  // penanda proses attack sedang berjalan
  bool _isLoading = false;

  // menampilkan hasil proses attack di UI
  String _status = "Belum ada proses";

  // pilih gambar stego dari galeri
  Future<void> _pickImage() async {
    final picker = ImagePicker();

    final picked = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (picked != null) {
      setState(() {
        _selectedImage = File(picked.path);
      });

      // tampilkan path gambar yang dipilih
      print("");
      print("===== STEGO IMAGE SELECTED =====");
      print("Path: ${picked.path}");
      print("================================");
    }
  }

  // ubah byte menjadi format hexadecimal
  String _hexByte(int value) {
    return "0x${value.toRadixString(16).padLeft(2, '0').toUpperCase()}";
  }

  // ubah byte menjadi format biner 8 bit
  String _binByte(int value) {
    return value.toRadixString(2).padLeft(8, '0');
  }

  // tampilkan rentang index yang dimodifikasi
  String _rangeText(AttackLogData log) {
    if (log.endIndex == null || log.endIndex == log.index) {
      return "index ${log.index}";
    }

    return "index ${log.index}-${log.endIndex}";
  }

  // tampilkan jumlah byte yang dimodifikasi
  String _totalModifiedText(AttackLogData log) {
    if (log.totalModified == null) {
      return "-";
    }

    return "${log.totalModified} byte(s)";
  }

  // tampilkan ringkasan attack pada payload
  void _printIdealAttackGenerationLog({
    required File result,
  }) {
    final log = _attackService.lastAttackLog;

    if (log == null) {
      print("");
      print("===== ATTACK GENERATION SUMMARY =====");
      print("Attack log tidak tersedia");
      print("Expected      : Poly1305 authentication failed");
      print("Output        : ${result.path}");
      print("=====================================");
      return;
    }

    print("");
    print("===== ATTACK GENERATION SUMMARY =====");
    print("Scenario       : ${log.scenario}");
    print("Target Region  : ${log.target}");
    print("Payload Format : [Length:4][Nonce:12][Tag/MAC:16][Ciphertext:N]");
    print("Modified Range : ${_rangeText(log)}");
    print("Total Modified : ${_totalModifiedText(log)}");
    print("First Change   : index ${log.index}");
    print("Before         : ${log.before} (${_hexByte(log.before)})");
    print("After          : ${log.after} (${_hexByte(log.after)})");
    print("Binary Pointer : ${_binByte(log.before)} -> ${_binByte(log.after)}");
    print("Description    : ${log.description}");
    print("Expected Result: Poly1305 authentication failed");
    print("Output File    : ${result.path}");
    print("=====================================");
  }

  // tampilkan ringkasan attack pada gambar
  void _printImageAttackGenerationLog({
    required String scenario,
    required String modification,
    required File result,
  }) {
    print("");
    print("===== IMAGE ATTACK GENERATION SUMMARY =====");
    print("Scenario       : $scenario");
    print("Modification   : $modification");
    print("Expected Result: Payload corrupted/Poly1305 authentication failed");
    print("Output File    : ${result.path}");
    print("===========================================");
  }

  // PAYLOAD ATTACK STATUS
  // susun status hasil attack untuk ditampilkan di UI
  String _statusFromLog({
    required File result,
  }) {
    final log = _attackService.lastAttackLog;

    if (log == null) {
      return "Attack berhasil\n\n"
          "Attack log tidak tersedia\n\n"
          "Expected:\n"
          "Poly1305 authentication failed\n\n"
          "File:\n${result.path}";
    }

    return "Attack berhasil\n\n"
        "Scenario: ${log.scenario}\n"
        "Target Region: ${log.target}\n"
        "Payload Format: [Length:4][Nonce:12][Tag/MAC:16][Ciphertext:N]\n"
        "Modified Range: ${_rangeText(log)}\n"
        "Total Modified: ${_totalModifiedText(log)}\n"
        "First Change: index ${log.index}\n"
        "Before: ${log.before} (${_hexByte(log.before)})\n"
        "After: ${log.after} (${_hexByte(log.after)})\n"
        "Binary Pointer: ${_binByte(log.before)} -> ${_binByte(log.after)}\n"
        "Description: ${log.description}\n\n"
        "Expected:\n"
        "Poly1305 authentication failed\n\n"
        "File:\n${result.path}";
  }

  // susun status attack gambar untuk ditampilkan di UI
  String _statusFromImageAttack({
    required String scenario,
    required String modification,
    required File result,
  }) {
    return "Attack berhasil\n\n"
        "Scenario: $scenario\n"
        "Modification: $modification\n\n"
        "Expected:\n"
        "Payload corrupted/Poly1305 authentication failed\n\n"
        "File:\n${result.path}";
  }

  // menjalankan attack sesuai tombol yang dipilih
  Future<void> _runAttack({
    required String attackType,
  }) async {
    // VALIDASI IMAGE
    // pastikan stego image sudah dipilih
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Pilih stego image dulu"),
        ),
      );

      return;
    }

    // START LOADING
    // tampilkan status proses attack
    setState(() {
      _isLoading = true;
      _status = "Menjalankan attack...";
    });

    try {
      File result;

      // NONCE LOW ATTACK
      // ubah 1 bit pada bagian nonce
      if (attackType == "nonce_low") {
        result = await _attackService.createNonceLowAttack(
          stegoImage: _selectedImage!,
        );
      }

      // NONCE HIGH ATTACK
      // ubah beberapa byte pada bagian nonce
      else if (attackType == "nonce_high") {
        result = await _attackService.createNonceHighAttack(
          stegoImage: _selectedImage!,
        );
      }

      // CIPHERTEXT LOW ATTACK
      // ubah 1 bit pada ciphertext
      else if (attackType == "cipher_low") {
        result = await _attackService.createCipherLowAttack(
          stegoImage: _selectedImage!,
        );
      }

      // CIPHERTEXT HIGH ATTACK
      // ubah banyak byte pada ciphertext
      else if (attackType == "cipher_high") {
        result = await _attackService.createCipherHighAttack(
          stegoImage: _selectedImage!,
        );
      }

      // TAG LOW ATTACK
      // ubah 1 bit pada tag Poly1305
      else if (attackType == "tag_low") {
        result = await _attackService.createTagLowAttack(
          stegoImage: _selectedImage!,
        );
      }

      // TAG HIGH ATTACK
      // ubah banyak byte pada tag Poly1305
      else if (attackType == "tag_high") {
        result = await _attackService.createTagHighAttack(
          stegoImage: _selectedImage!,
        );
      }

      // CROP 10 ATTACK
      // potong gambar sebesar 10 persen
      else if (attackType == "crop_10") {
        result = await _attackService.createCrop10Attack(
          stegoImage: _selectedImage!,
        );

        _printImageAttackGenerationLog(
          scenario: "Cropping Attack",
          modification: "Crop 10%",
          result: result,
        );

        setState(() {
          _status = _statusFromImageAttack(
            scenario: "Cropping Attack",
            modification: "Crop 10%",
            result: result,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Cropping attack image berhasil dibuat"),
            ),
          );
        }

        return;
      }

      // CROP 20 ATTACK
      // potong gambar sebesar 20 persen
      else if (attackType == "crop_20") {
        result = await _attackService.createCrop20Attack(
          stegoImage: _selectedImage!,
        );

        _printImageAttackGenerationLog(
          scenario: "Cropping Attack",
          modification: "Crop 20%",
          result: result,
        );

        setState(() {
          _status = _statusFromImageAttack(
            scenario: "Cropping Attack",
            modification: "Crop 20%",
            result: result,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Cropping attack image berhasil dibuat"),
            ),
          );
        }

        return;
      }

      // CROP 30 ATTACK
      // potong gambar sebesar 30 persen
      else if (attackType == "crop_30") {
        result = await _attackService.createCrop30Attack(
          stegoImage: _selectedImage!,
        );

        _printImageAttackGenerationLog(
          scenario: "Cropping Attack",
          modification: "Crop 30%",
          result: result,
        );

        setState(() {
          _status = _statusFromImageAttack(
            scenario: "Cropping Attack",
            modification: "Crop 30%",
            result: result,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Cropping attack image berhasil dibuat"),
            ),
          );
        }

        return;
      }

      // COMPRESSION Q50 ATTACK
      // kompres gambar dengan kualitas JPEG 50 persen
      else if (attackType == "q50") {
        result = await _attackService.createCompressionQ50Attack(
          stegoImage: _selectedImage!,
        );

        _printImageAttackGenerationLog(
          scenario: "Compression Attack",
          modification: "JPEG Quality 50% (Q50)",
          result: result,
        );

        setState(() {
          _status = _statusFromImageAttack(
            scenario: "Compression Attack",
            modification: "JPEG Quality 50% (Q50)",
            result: result,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Compression attack image berhasil dibuat"),
            ),
          );
        }

        return;
      }

      // COMPRESSION Q60 ATTACK
      // kompres gambar dengan kualitas JPEG 60 persen
      else if (attackType == "q60") {
        result = await _attackService.createCompressionQ60Attack(
          stegoImage: _selectedImage!,
        );

        _printImageAttackGenerationLog(
          scenario: "Compression Attack",
          modification: "JPEG Quality 60% (Q60)",
          result: result,
        );

        setState(() {
          _status = _statusFromImageAttack(
            scenario: "Compression Attack",
            modification: "JPEG Quality 60% (Q60)",
            result: result,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Compression attack image berhasil dibuat"),
            ),
          );
        }

        return;
      }

      // COMPRESSION Q70 ATTACK
      // kompres gambar dengan kualitas JPEG 70 persen
      else if (attackType == "q70") {
        result = await _attackService.createCompressionQ70Attack(
          stegoImage: _selectedImage!,
        );

        _printImageAttackGenerationLog(
          scenario: "Compression Attack",
          modification: "JPEG Quality 70% (Q70)",
          result: result,
        );

        setState(() {
          _status = _statusFromImageAttack(
            scenario: "Compression Attack",
            modification: "JPEG Quality 70% (Q70)",
            result: result,
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Compression attack image berhasil dibuat"),
            ),
          );
        }

        return;
      }

      // CIPHER TAG ATTACK
      // ubah bagian ciphertext dan tag
      else {
        result = await _attackService.createCipherTagAttack(
          stegoImage: _selectedImage!,
        );
      }

      // PRINT PAYLOAD ATTACK LOG
      // tampilkan ringkasan attack payload
      _printIdealAttackGenerationLog(
        result: result,
      );

      // tampilkan hasil attack di UI
      setState(() {
        _status = _statusFromLog(
          result: result,
        );
      });

      // tampilkan notifikasi attack berhasil
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Attack image berhasil dibuat"),
          ),
        );
      }
    } catch (e) {
      // PRINT ERROR LOG
      // tampilkan log jika attack gagal
      print("");
      print("===== ATTACK FAILED =====");
      print("Attack Type: $attackType");
      print("Error: $e");
      print("=========================");

      // tampilkan error di UI
      setState(() {
        _status = "Attack gagal:\n$e";
      });

      // tampilkan notifikasi gagal
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Attack gagal: $e"),
          ),
        );
      }
    } finally {
      // STOP LOADING
      // hentikan indikator loading
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // judul halaman attack test
      appBar: AppBar(
        title: const Text("Attack Test"),
      ),

      // BODY
      // konten halaman bisa discroll
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // tampilkan preview stego image
            Container(
              height: 220,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(12),
              ),
              child: _selectedImage == null
                  ? const Center(
                      child: Text("Belum ada stego image"),
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        _selectedImage!,
                        fit: BoxFit.cover,
                      ),
                    ),
            ),

            const SizedBox(height: 20),

            // tombol untuk memilih stego image
            ElevatedButton(
              onPressed: _isLoading ? null : _pickImage,
              child: const Text("Pilih Stego Image"),
            ),

            const SizedBox(height: 20),

            // NONCE LOW BUTTON
            // jalankan nonce low attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "nonce_low");
                    },
              child: const Text("Nonce Low Attack"),
            ),

            const SizedBox(height: 12),

            // NONCE HIGH BUTTON
            // jalankan nonce high attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "nonce_high");
                    },
              child: const Text("Nonce High Attack"),
            ),

            const SizedBox(height: 12),

            // CIPHERTEXT LOW BUTTON
            // jalankan ciphertext low attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "cipher_low");
                    },
              child: const Text("Ciphertext Low Attack"),
            ),

            const SizedBox(height: 12),

            // CIPHERTEXT HIGH BUTTON
            // jalankan ciphertext high attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "cipher_high");
                    },
              child: const Text("Ciphertext High Attack"),
            ),

            const SizedBox(height: 12),

            // TAG LOW BUTTON
            // jalankan tag low attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "tag_low");
                    },
              child: const Text("Tag Low Attack"),
            ),

            const SizedBox(height: 12),

            // TAG HIGH BUTTON
            // jalankan tag high attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "tag_high");
                    },
              child: const Text("Tag High Attack"),
            ),

            const SizedBox(height: 12),

            // CIPHER TAG BUTTON
            // jalankan cipher dan tag attack
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "cipher_tag");
                    },
              child: const Text("Cipher + Tag Attack"),
            ),

            const SizedBox(height: 24),

            const Divider(),

            const SizedBox(height: 12),

            // CROPPING TITLE
            // judul bagian cropping attack
            const Text(
              "Cropping Attack",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // CROP 10 BUTTON
            // jalankan cropping attack 10 persen
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "crop_10");
                    },
              child: const Text("Cropping Attack 10%"),
            ),

            const SizedBox(height: 12),

            // CROP 20 BUTTON
            // jalankan cropping attack 20 persen
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "crop_20");
                    },
              child: const Text("Cropping Attack 20%"),
            ),

            const SizedBox(height: 12),

            // CROP 30 BUTTON
            // jalankan cropping attack 30 persen
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "crop_30");
                    },
              child: const Text("Cropping Attack 30%"),
            ),

            const SizedBox(height: 24),

            const Divider(),

            const SizedBox(height: 12),

            // COMPRESSION TITLE
            // judul bagian compression attack
            const Text(
              "Compression Attack",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // Q50 BUTTON
            // jalankan compression attack Q50
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "q50");
                    },
              child: const Text("JPEG Quality 50% (Q50)"),
            ),

            const SizedBox(height: 12),

            // Q60 BUTTON
            // jalankan compression attack Q60
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "q60");
                    },
              child: const Text("JPEG Quality 60% (Q60)"),
            ),

            const SizedBox(height: 12),

            // Q70 BUTTON
            // jalankan compression attack Q70
            ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      _runAttack(attackType: "q70");
                    },
              child: const Text("JPEG Quality 70% (Q70)"),
            ),

            const SizedBox(height: 24),

            // tampil saat proses attack berjalan
            if (_isLoading)
              const Center(
                child: CircularProgressIndicator(),
              ),

            const SizedBox(height: 20),

            // STATUS BOX
            // tampilkan ringkasan hasil attack
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_status),
            ),

            const SizedBox(height: 20),

            // DEBUG LABEL
            // tampil hanya pada mode debug
            if (kDebugMode)
              const Text(
                "Debug Mode Active",
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }
}