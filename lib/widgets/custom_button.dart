// lib Flutter untuk membuat tampilan UI
import 'package:flutter/material.dart';

// IMPORT COLORS
// ambil warna custom dari file colors.dart
import '../utils/colors.dart';

// widget tombol yang bisa dipakai ulang di banyak halaman
class CustomButton extends StatelessWidget {
  // BUTTON TEXT
  // teks yang akan ditampilkan pada tombol
  final String text;

  // BUTTON ACTION
  // fungsi yang dijalankan saat tombol ditekan
  final VoidCallback onPressed;

  // CONSTRUCTOR
  // menerima text dan fungsi onPressed dari halaman pemanggil
  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    // BUTTON SIZE
    // atur ukuran tombol agar konsisten
    return SizedBox(
      width: 220,
      height: 55,

      // ELEVATED BUTTON
      // tombol utama dengan efek material design
      child: ElevatedButton(
        // BUTTON STYLE
        // atur warna dan bentuk tombol
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,

          // BORDER RADIUS
          // buat sudut tombol menjadi melengkung
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),

        // ON PRESSED
        // menjalankan fungsi ketika tombol diklik
        onPressed: onPressed,

        // BUTTON TEXT
        // menampilkan teks pada tombol
        child: Text(
          text,

          // TEXT STYLE
          // atur warna dan ukuran teks tombol
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}