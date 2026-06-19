import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DecryptionAttemptService {
  // SECURE STORAGE INSTANCE
  // penyimpanan aman untuk data percobaan gagal
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  // STORAGE KEY
  // nama key untuk menyimpan data di secure storage
  static const String _failedAttemptKey = 'failed_decryption_attempts';
  static const String _lockedUntilKey = 'decryption_locked_until';

  // ambil jumlah percobaan dekripsi gagal
  Future<int> getFailedAttempts() async {
    final value = await _storage.read(key: _failedAttemptKey);

    return int.tryParse(value ?? '0') ?? 0;
  }

  // ambil waktu sampai kapan dekripsi dikunci
  Future<DateTime?> getLockedUntil() async {
    final value = await _storage.read(key: _lockedUntilKey);

    if (value == null || value.isEmpty) {
      return null;
    }

    return DateTime.tryParse(value);
  }

  // LOCK STATUS
  // cek apakah user masih dalam masa lock
  Future<bool> isLocked() async {
    final lockedUntil = await getLockedUntil();

    if (lockedUntil == null) {
      return false;
    }

    final now = DateTime.now();

    if (now.isBefore(lockedUntil)) {
      return true;
    }

    // hapus lock jika waktunya sudah habis
    await _storage.delete(key: _lockedUntilKey);

    return false;
  }

  // ambil sisa waktu lock
  Future<Duration> getRemainingLockDuration() async {
    final lockedUntil = await getLockedUntil();

    if (lockedUntil == null) {
      return Duration.zero;
    }

    final remaining = lockedUntil.difference(DateTime.now());

    if (remaining.isNegative) {
      return Duration.zero;
    }

    return remaining;
  }

  // catat satu percobaan dekripsi gagal
  Future<void> registerFailedAttempt() async {
    final currentAttempts = await getFailedAttempts();
    final newAttempts = currentAttempts + 1;

    await _storage.write(
      key: _failedAttemptKey,
      value: newAttempts.toString(),
    );

    // tentukan durasi lock berdasarkan jumlah gagal
    final lockDuration = _getLockDuration(newAttempts);

    if (lockDuration != null) {
      final lockedUntil = DateTime.now().add(lockDuration);

      await _storage.write(
        key: _lockedUntilKey,
        value: lockedUntil.toIso8601String(),
      );
    }
  }

  // aturan durasi lock berdasarkan jumlah gagal
  Duration? _getLockDuration(int failedAttempts) {
    if (failedAttempts >= 8) {
      return const Duration(minutes: 60);
    }

    if (failedAttempts == 7) {
      return const Duration(minutes: 30);
    }

    if (failedAttempts == 6) {
      return const Duration(minutes: 10);
    }

    if (failedAttempts == 5) {
      return const Duration(minutes: 5);
    }

    // gagal 1 sampai 4 kali masih boleh mencoba lagi
    return null;
  }

  // hapus data gagal jika dekripsi berhasil
  Future<void> resetAttempts() async {
    await _storage.delete(key: _failedAttemptKey);
    await _storage.delete(key: _lockedUntilKey);
  }

  // buat pesan sisa waktu lock
  Future<String> getLockMessage() async {
    final remaining = await getRemainingLockDuration();

    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;

    if (minutes > 0) {
      return 'Too many failed attempts. Please try again in $minutes minute(s) and $seconds second(s).';
    }

    return 'Too many failed attempts. Please try again in $seconds second(s).';
  }
}