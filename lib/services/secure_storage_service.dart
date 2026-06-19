import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  // SECURE STORAGE INSTANCE
  // penyimpanan aman untuk data sensitif
  final FlutterSecureStorage storage =
      const FlutterSecureStorage();

  // SAVE KEY
  // simpan kunci rahasia secara aman
  Future<void> saveKey(String key) async {
    await storage.write(
      key: 'secret_key',
      value: key,
    );
  }

  // GET KEY
  // ambil kunci rahasia yang tersimpan
  Future<String?> getKey() async {
    return await storage.read(
      key: 'secret_key',
    );
  }
}