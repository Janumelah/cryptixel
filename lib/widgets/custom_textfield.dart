// lib Flutter untuk membuat komponen tampilan UI
import 'package:flutter/material.dart';

// IMPORT COLORS
// mengambil warna custom dari file colors.dart
import '../utils/colors.dart';

// input field yang bisa dipakai ulang di banyak halaman
class CustomTextField extends StatelessWidget {
  // CONTROLLER
  // untuk mengambil/mengatur isi input
  final TextEditingController controller;

  // teks petunjuk yang muncul saat input kosong
  final String hint;

  // untuk menyembunyikan teks, misal input key/password
  final bool obscure;

  // CONSTRUCTOR
  // menerima controller, hint, dan pilihan obscure
  const CustomTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.obscure = false,
  });

  @override
  Widget build(BuildContext context) {
    // TEXT FIELD CONTAINER
    // bungkus TextField agar tampilannya konsisten
    return Container(
      width: 250,

      // CONTAINER STYLE
      // atur warna background dan sudut melengkung
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(16),
      ),

      // TEXT FIELD
      // komponen input teks dari Flutter
      child: TextField(
        // INPUT CONTROLLER
        // menghubungkan TextField dengan controller
        controller: controller,

        // jika true, teks input disembunyikan
        obscureText: obscure,

        // atur tampilan bagian dalam TextField
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hint,

          // INPUT PADDING
          // untuk jarak kiri dan kanan pada teks input
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
          ),
        ),
      ),
    );
  }
}