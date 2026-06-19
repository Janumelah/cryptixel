import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:cryptixel/utils/colors.dart';
import 'package:cryptixel/widgets/custom_button.dart';

import 'package:cryptixel/screens/encode_screen.dart';
import 'package:cryptixel/screens/decode_screen.dart';
import 'package:cryptixel/screens/attack_test_screen.dart';
import 'package:cryptixel/screens/analysis_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
  });

  // DEBUG FLAG
  // true
  // false
  static const bool enableDebugMenuManually =
      false;

  // FINAL DEBUG MENU FLAG
  static const bool showDebugMenu =
      kDebugMode && enableDebugMenuManually;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // warna latar halaman utama
      backgroundColor:
          AppColors.background,

      // posisi konten di tengah layar
      body: Center(
        child: Column(
          // susun konten di tengah secara vertikal
          mainAxisAlignment:
              MainAxisAlignment.center,

          children: [
            // APP TITLE
            // judul utama aplikasi
            const Text(
              "CRYPTIXEL",
              style: TextStyle(
                fontSize: 36,
                fontWeight:
                    FontWeight.bold,
                color:
                    AppColors.primary,
              ),
            ),

            const SizedBox(
              height: 8,
            ),

            // APP SUBTITLE
            // keterangan singkat aplikasi
            const Text(
              "Secure Message App",
            ),

            const SizedBox(
              height: 80,
            ),

            // ENCODE BUTTON
            // buka halaman encode pesan
            CustomButton(
              text: "Encode Message",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const EncodeScreen(),
                  ),
                );
              },
            ),

            const SizedBox(
              height: 30,
            ),

            // DECODE BUTTON
            // buka halaman decode pesan
            CustomButton(
              text: "Decode Message",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const DecodeMessageScreen(),
                  ),
                );
              },
            ),

            // DEBUG MENU
            // hanya muncul saat debug mode dan manual flag true
            if (showDebugMenu) ...[
              const SizedBox(
                height: 30,
              ),

              // ATTACK TEST BUTTON
              // buka halaman pengujian serangan
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const AttackTestScreen(),
                    ),
                  );
                },
                child: const Text(
                  "Attack Test",
                ),
              ),

              const SizedBox(
                height: 16,
              ),

              // ANALYSIS BUTTON
              // buka halaman analisis pengujian
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const AnalysisScreen(),
                    ),
                  );
                },
                child: const Text(
                  "Analysis",
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}