class MarService {
  // ANALYZE MAR
  // hitung akurasi pesan hasil ekstraksi
  Map<String, dynamic> analyzeMAR({
    required String originalMessage,
    required String recoveredMessage,
  }) {

    // total karakter pesan asli
    final totalCharacters =
        originalMessage.length;

    // hitung karakter yang sama pada posisi yang sama
    final correctCharacters =
        _countCorrectCharacters(
      originalMessage,
      recoveredMessage,
    );

    // MAR VALUE
    // hitung persentase karakter yang benar
    final mar =
        totalCharacters == 0
            ? 100.0
            : (correctCharacters / totalCharacters) * 100;

    // tampilkan hasil analisis MAR di terminal
    print("");
    print("========== MAR ANALYSIS ==========");
    print("Original Length    : ${originalMessage.length}");
    print("Recovered Length   : ${recoveredMessage.length}");
    print("Correct Characters : $correctCharacters");
    print("Total Characters   : $totalCharacters");
    print("MAR                : ${mar.toStringAsFixed(6)}%");
    print("==================================");

    // RETURN RESULT
    // kirim hasil analisis ke pemanggil fungsi
    return {
      "originalLength": originalMessage.length,
      "recoveredLength": recoveredMessage.length,
      "correctCharacters": correctCharacters,
      "totalCharacters": totalCharacters,
      "mar": mar.toStringAsFixed(6),
    };
  }

  // hitung karakter benar berdasarkan posisi yang sama
  int _countCorrectCharacters(
    String original,
    String recovered,
  ) {
    int correct = 0;

    // ambil panjang terkecil agar index tidak error
    final minLength =
        original.length < recovered.length
            ? original.length
            : recovered.length;

    // bandingkan karakter satu per satu
    for (int i = 0; i < minLength; i++) {
      if (original[i] == recovered[i]) {
        correct++;
      }
    }

    return correct;
  }
}