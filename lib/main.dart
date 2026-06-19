import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

// MAIN PROGRAM
// titik awal aplikasi dijalankan
void main() {
  runApp(
    const CryptixelApp(),
  );
}

// ROOT APP
// widget utama aplikasi Cryptixel
class CryptixelApp extends StatelessWidget {
  const CryptixelApp({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // hilangkan tulisan debug di pojok kanan atas
      debugShowCheckedModeBanner: false,

      // halaman pertama yang ditampilkan
      home: const HomeScreen(),
    );
  }
}