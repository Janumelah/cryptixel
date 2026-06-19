import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';

import '../utils/colors.dart';
import '../widgets/custom_button.dart';

class ResultScreen extends StatelessWidget {

  // gambar stego hasil embedding
  final File imageFile;

  const ResultScreen({
    super.key,
    required this.imageFile,
  });

  // simpan gambar stego ke gallery
  Future<void> saveImage(
    BuildContext context,
  ) async {
    try {
      // simpan gambar ke album Cryptixel
      final result =
          await GallerySaver.saveImage(
        imageFile.path,
        albumName: "Cryptixel",
      );

      // SAVE SUCCESS
      // tampilkan pesan jika berhasil
      if (result == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Image berhasil disimpan ke Gallery",
            ),
          ),
        );
      }

      // SAVE FAILED
      // tampilkan pesan jika gagal
      else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Gagal menyimpan image",
            ),
          ),
        );
      }
    }

    // ERROR HANDLING
    // tampilkan error jika save bermasalah
    catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Error: $e",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // BACKGROUND
      // warna latar halaman
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
      ),

      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            // IMAGE PREVIEW
            // tampilkan gambar stego
            Container(
              width: 250,
              height: 250,

              decoration: BoxDecoration(
                borderRadius:
                    BorderRadius.circular(16),
              ),

              clipBehavior: Clip.hardEdge,

              child: Image.file(
                imageFile,
                fit: BoxFit.cover,
              ),
            ),

            const SizedBox(height: 20),

            // STATUS TITLE
            // label status hasil embedding
            const Text(
              "Status:",
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            // STATUS MESSAGE
            const Text(
              "Message Embedded Successfully",
            ),

            const SizedBox(height: 30),

            // tombol menyimpan gambar ke gallery
            CustomButton(
              text: "Save Image",

              onPressed: () {
                saveImage(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}