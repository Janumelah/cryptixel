// IMPORT PACKAGE
// library bawaan dart dan service pengujian
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptixel/services/crypto_test_service.dart';
import 'package:cryptixel/services/manual_chacha20_poly1305_service.dart';

// KONSTANTA PENGUJIAN
// nilai default untuk proses encode
const String defaultMessage = 'This is the word of a butterfly';
const String defaultKey = 'Testing';

// MAIN PROGRAM
// mode terminal: encode atau decode
void main(List<String> args) async {
  if (args.isEmpty) {
    _printUsage();
    return;
  }

  final mode = args[0].toLowerCase();

  switch (mode) {
    case 'encode':
      await _runEncode();
      break;

    case 'decode':
      if (args.length < 3) {
        print('Error: payload hex dan key harus dimasukkan.');
        print('');
        print('Contoh:');
        print(
          'dart run tool/compare_chacha20_poly1305.dart decode <payload_hex> key',
        );
        return;
      }

      final payloadHex = args[1];
      final keyString = args[2];

      await _runDecode(
        payloadHex: payloadHex,
        keyString: keyString,
      );
      break;

    default:
      _printUsage();
  }
}

// MODE ENCODE
// plaintext dan key diambil dari konstanta kode
// output utama: payload hex untuk mode decode
Future<void> _runEncode() async {
  _printHeader(
    title: 'MODE ENCODE',
    subtitle: 'ChaCha20-Poly1305 library dan manual',
  );

  final cryptoTestService = CryptoTestService();

  final message = defaultMessage;
  final keyString = defaultKey;
  final keyBytes = _keyStringTo32Bytes(keyString);

  // nonce dibuat dinamis satu kali,
  // lalu dipakai bersama oleh library dan manual
  final nonce = _generateNonce();

  final plainTextBytes = Uint8List.fromList(
    utf8.encode(message),
  );

  print('\n[INPUT ENKRIPSI]');
  print('Plaintext : $message');
  print('Key       : ${_shortHex(keyBytes)}');
  print('Nonce     : ${_toHex(nonce)}');

  final libraryEncode = await _encryptLibrary(
    cryptoTestService: cryptoTestService,
    message: message,
    keyString: keyString,
    nonce: nonce,
  );

  final manualEncode = _encryptManual(
    keyBytes: keyBytes,
    nonce: nonce,
    plainTextBytes: plainTextBytes,
  );

  final isCipherSame = _listEqual(
    libraryEncode.result.cipherText,
    manualEncode.result.cipherText,
  );

  final isMacSame = _listEqual(
    libraryEncode.result.mac,
    manualEncode.result.mac,
  );

  final isPayloadSame = _listEqual(
    libraryEncode.result.payload,
    manualEncode.result.payload,
  );

  print('\n[HASIL ENKRIPSI]');
  print('Struktur payload: nonce 12 byte + mac 16 byte + ciphertext');
  print('Payload library : ${_shortHex(libraryEncode.result.payload)}');
  print('Payload manual  : ${_shortHex(manualEncode.result.payload)}');

  print('\n[PAYLOAD HEX UNTUK DEKRIPSI]');
  print('Copy payload untuk mode decode:');
  print('');
  print('PAYLOAD_HEX=${_toHex(libraryEncode.result.payload)}');

  print('\n[VALIDASI LIBRARY DAN MANUAL]');
  print('Ciphertext sama : ${_yesNo(isCipherSame)}');
  print('MAC sama        : ${_yesNo(isMacSame)}');
  print('Payload sama    : ${_yesNo(isPayloadSame)}');

  print('\n[BENCHMARK ENKRIPSI]');
  print('Enkripsi library : ${libraryEncode.ms.toStringAsFixed(3)} ms');
  print('Enkripsi manual  : ${manualEncode.ms.toStringAsFixed(3)} ms');

  final isValid = isCipherSame && isMacSame && isPayloadSame;

  _printStatus(
    label: 'encode',
    isValid: isValid,
  );

  print('\n[LANJUT DEKRIPSI]');
  print('Jalankan perintah:');
  print(
    'dart run tool/compare_chacha20_poly1305.dart decode <PAYLOAD_HEX> key',
  );
}

// MODE DECODE
// payload hex dan key wajib diketik lewat terminal
// jika key salah, plaintext tidak ditampilkan
Future<void> _runDecode({
  required String payloadHex,
  required String keyString,
}) async {
  _printHeader(
    title: 'MODE DECODE',
    subtitle: 'payload + key dari terminal',
  );

  final cryptoTestService = CryptoTestService();

  try {
    final keyBytes = _keyStringTo32Bytes(keyString);
    final payload = _hexToBytes(payloadHex);
    final parsedPayload = _parsePayload(payload);

    final nonce = parsedPayload['nonce']!;
    final mac = parsedPayload['mac']!;
    final cipherText = parsedPayload['cipherText']!;

    print('\n[INPUT DEKRIPSI]');
    print('Input awal : payload + key');
    print('Payload    : ${_shortHex(payload)}');
    print('Key        : ${_shortHex(keyBytes)}');

    print('\n[PARSING PAYLOAD]');
    print('Struktur   : nonce 12 byte + mac 16 byte + ciphertext');
    print('Nonce      : ${_toHex(nonce)}');
    print('MAC        : ${_shortHex(mac)}');
    print('CipherText : ${_shortHex(cipherText)}');

    final libraryDecrypt = await _measureAsync<String>(() async {
      return await cryptoTestService.decryptWithInput(
        cipherText: cipherText,
        nonce: nonce,
        mac: mac,
        key: keyString,
      );
    });

    final manualDecrypt = _measureSync<Uint8List>(() {
      return ManualChaCha20Poly1305Service.decrypt(
        key: keyBytes,
        nonce: nonce,
        cipherText: cipherText,
        mac: mac,
      );
    });

    final libraryPlainText = libraryDecrypt.result;
    final manualPlainText = utf8.decode(manualDecrypt.result);

    final isPlainTextSame = libraryPlainText == manualPlainText;

    print('\n[HASIL DEKRIPSI]');
    print('Plaintext library: $libraryPlainText');
    print('Plaintext manual : $manualPlainText');
    print('Hasil sama       : ${_yesNo(isPlainTextSame)}');

    print('\n[BENCHMARK DEKRIPSI]');
    print('Dekripsi library : ${libraryDecrypt.ms.toStringAsFixed(3)} ms');
    print('Dekripsi manual  : ${manualDecrypt.ms.toStringAsFixed(3)} ms');

    _printStatus(
      label: 'decode',
      isValid: isPlainTextSame,
    );
  } catch (e) {
    print('\n[HASIL DEKRIPSI]');
    print('Dekripsi gagal.');
    print('Autentikasi ChaCha20-Poly1305 tidak valid.');
    print('Plaintext tidak ditampilkan.');
    print('');
    print('Status decode: DITOLAK/TIDAK VALID');
  }
}

// ENCRYPT HELPER
// fungsi pembantu untuk enkripsi library dan manual
Future<BenchmarkResult<PayloadData>> _encryptLibrary({
  required CryptoTestService cryptoTestService,
  required String message,
  required String keyString,
  required Uint8List nonce,
}) async {
  return await _measureAsync<PayloadData>(() async {
    final result = await cryptoTestService.encryptWithNonce(
      message: message,
      key: keyString,
      nonce: nonce,
    );

    final cipherText = result['cipherText']!;
    final mac = result['mac']!;

    final payload = _buildPayload(
      nonce: nonce,
      mac: mac,
      cipherText: cipherText,
    );

    return PayloadData(
      nonce: nonce,
      mac: mac,
      cipherText: cipherText,
      payload: payload,
    );
  });
}

BenchmarkResult<PayloadData> _encryptManual({
  required Uint8List keyBytes,
  required Uint8List nonce,
  required Uint8List plainTextBytes,
}) {
  return _measureSync<PayloadData>(() {
    final result = ManualChaCha20Poly1305Service.encrypt(
      key: keyBytes,
      nonce: nonce,
      plainText: plainTextBytes,
    );

    final cipherText = result['cipherText']!;
    final mac = result['mac']!;

    final payload = _buildPayload(
      nonce: nonce,
      mac: mac,
      cipherText: cipherText,
    );

    return PayloadData(
      nonce: nonce,
      mac: mac,
      cipherText: cipherText,
      payload: payload,
    );
  });
}

// PAYLOAD HELPER
// membentuk dan membaca payload
class PayloadData {
  final Uint8List nonce;
  final Uint8List mac;
  final Uint8List cipherText;
  final Uint8List payload;

  PayloadData({
    required this.nonce,
    required this.mac,
    required this.cipherText,
    required this.payload,
  });
}

Uint8List _buildPayload({
  required Uint8List nonce,
  required Uint8List mac,
  required Uint8List cipherText,
}) {
  if (nonce.length != 12) {
    throw Exception('Nonce harus 12 byte');
  }

  if (mac.length != 16) {
    throw Exception('MAC harus 16 byte');
  }

  final payload = BytesBuilder();

  payload.add(nonce);
  payload.add(mac);
  payload.add(cipherText);

  return payload.toBytes();
}

Map<String, Uint8List> _parsePayload(Uint8List payload) {
  if (payload.length < 28) {
    throw Exception('Payload terlalu pendek');
  }

  final nonce = Uint8List.fromList(
    payload.sublist(0, 12),
  );

  final mac = Uint8List.fromList(
    payload.sublist(12, 28),
  );

  final cipherText = Uint8List.fromList(
    payload.sublist(28),
  );

  return {
    'nonce': nonce,
    'mac': mac,
    'cipherText': cipherText,
  };
}

// BENCHMARK HELPER
// menghitung waktu proses dalam milidetik
class BenchmarkResult<T> {
  final T result;
  final double ms;

  BenchmarkResult({
    required this.result,
    required this.ms,
  });
}

BenchmarkResult<T> _measureSync<T>(
  T Function() process,
) {
  final stopwatch = Stopwatch()..start();

  final result = process();

  stopwatch.stop();

  return BenchmarkResult<T>(
    result: result,
    ms: stopwatch.elapsedMicroseconds / 1000,
  );
}

Future<BenchmarkResult<T>> _measureAsync<T>(
  Future<T> Function() process,
) async {
  final stopwatch = Stopwatch()..start();

  final result = await process();

  stopwatch.stop();

  return BenchmarkResult<T>(
    result: result,
    ms: stopwatch.elapsedMicroseconds / 1000,
  );
}

// UTILITY HELPER
// fungsi kecil untuk konversi dan perbandingan data
Uint8List _keyStringTo32Bytes(String key) {
  return Uint8List.fromList(
    utf8.encode(
      key.padRight(32).substring(0, 32),
    ),
  );
}

Uint8List _hexToBytes(String hex) {
  final cleanedHex = hex
      .replaceAll(' ', '')
      .replaceAll('\n', '')
      .replaceAll('\r', '');

  if (cleanedHex.length % 2 != 0) {
    throw Exception('Hex tidak valid: jumlah karakter harus genap');
  }

  final bytes = <int>[];

  for (int i = 0; i < cleanedHex.length; i += 2) {
    final byte = int.parse(
      cleanedHex.substring(i, i + 2),
      radix: 16,
    );

    bytes.add(byte);
  }

  return Uint8List.fromList(bytes);
}

String _toHex(List<int> data) {
  return data
      .map(
        (byte) => byte.toRadixString(16).padLeft(2, '0'),
      )
      .join();
}

String _shortHex(
  List<int> data, {
  int maxBytes = 16,
}) {
  final shown = data.take(maxBytes).toList();

  final hex = shown
      .map(
        (byte) => byte.toRadixString(16).padLeft(2, '0'),
      )
      .join();

  if (data.length <= maxBytes) {
    return '$hex (${data.length} byte)';
  }

  return '$hex... (${data.length} byte)';
}

bool _listEqual(List<int> a, List<int> b) {
  if (a.length != b.length) {
    return false;
  }

  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }

  return true;
}

// NONCE DINAMIS
// nonce dibuat random sekali saat encode, lalu dipakai bersama oleh library dan manual
Uint8List _generateNonce() {
  final random = Random.secure();

  return Uint8List.fromList(
    List<int>.generate(
      12,
      (_) => random.nextInt(256),
    ),
  );
}

String _yesNo(bool value) {
  return value ? 'YA' : 'TIDAK';
}

void _printHeader({
  required String title,
  required String subtitle,
}) {
  print('========================================');
  print(' $title');
  print(' $subtitle');
  print('========================================');
}

void _printStatus({
  required String label,
  required bool isValid,
}) {
  if (isValid) {
    print('\nStatus $label: VALID');
  } else {
    print('\nStatus $label: TIDAK VALID');
  }
}

// USAGE INFO
// menampilkan contoh perintah jika mode belum dipilih
void _printUsage() {
  print('========================================');
  print(' PENGUJIAN CHACHA20-POLY1305');
  print('========================================');
  print('');
  print('Mode:');
  print('');
  print('1. Encode');
  print('   dart run tool/compare_chacha20_poly1305.dart encode');
  print('');
  print('2. Decode');
  print(
    '   dart run tool/compare_chacha20_poly1305.dart decode <payload_hex> <key>',
  );
}