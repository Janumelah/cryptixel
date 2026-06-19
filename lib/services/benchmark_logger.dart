class BenchmarkLogger {

  // simpan waktu mulai berdasarkan nama proses
  static final Map<String, DateTime>
      _startTimes = {};

  // START TIMER
  // mulai menghitung waktu proses
  static void start(String key) {
    _startTimes[key] = DateTime.now();
  }

  // END TIMER
  // akhiri timer dan kembalikan durasi dalam ms
  static double end(String key) {
    final end = DateTime.now();

    final start = _startTimes[key];

    // TIMER VALIDATION
    // pastikan timer sudah dimulai
    if (start == null) {
      throw Exception(
        "Timer $key not started",
      );
    }

    // DURATION
    // hitung selisih waktu dalam microseconds
    final microseconds =
        end
            .difference(start)
            .inMicroseconds;

    // CONVERT TO MS
    // ubah microseconds menjadi milliseconds
    final duration =
        microseconds / 1000;

    // CLEAR TIMER
    // hapus timer setelah selesai dipakai
    _startTimes.remove(key);

    return duration;
  }

  // PRINT LOG
  // log manual jika dibutuhkan
  static void log(
    String label,
    double value,
    String unit,
  ) {
    print(
      "$label: ${value.toStringAsFixed(2)} $unit",
    );
  }
}