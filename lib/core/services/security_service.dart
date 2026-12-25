import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Menghitung percobaan yang salah dan jeda tunggunya, yang makin lama setiap
/// kali salah lagi. Hitungannya disimpan supaya menutup aplikasi tidak
/// mengulangnya dari nol.
class _AttemptLimit {
  _AttemptLimit(this._storage, this._key);

  static const _firstDelayAt = 5;
  static const _delays = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  final FlutterSecureStorage _storage;
  final String _key;

  int failures = 0;
  DateTime? _lockedUntil;
  late final Future<void> loaded = _load();

  Duration get _delay {
    final step = failures - _firstDelayAt;
    return step < 0 ? Duration.zero : _delays[min(step, _delays.length - 1)];
  }

  int get secondsLeft {
    final until = _lockedUntil;
    if (until == null) return 0;
    final left = until.difference(DateTime.now());
    if (left <= Duration.zero) return 0;
    // Jam ponsel yang dimundurkan tidak boleh memperpanjang jedanya
    if (left > _delay) _lockedUntil = DateTime.now().add(_delay);
    return (min(left.inMilliseconds, _delay.inMilliseconds) / 1000).ceil();
  }

  Future<void> _load() async {
    try {
      final parts = (await _storage.read(key: _key))?.split('|');
      if (parts == null || parts.length != 2) return;
      failures = int.parse(parts[0]);
      _lockedUntil = DateTime.fromMillisecondsSinceEpoch(int.parse(parts[1]));
    } catch (_) {
      // Hitungan yang tidak terbaca dimulai dari nol
    }
  }

  Future<void> recordFailure() async {
    failures++;
    final until = DateTime.now().add(_delay);
    _lockedUntil = until;
    await _storage.write(
      key: _key,
      value: '$failures|${until.millisecondsSinceEpoch}',
    );
  }

  Future<void> clear() async {
    if (failures == 0) return;
    forget();
    await _storage.delete(key: _key);
  }

  void forget() {
    failures = 0;
    _lockedUntil = null;
  }
}

class SecurityService {
  static const String _keyPinHash = 'secure_pin_hash';
  static const String _keyPinSalt = 'secure_pin_salt';

  final FlutterSecureStorage _storage;
  final _AttemptLimit _pinLimit;
  final _AttemptLimit _recoveryLimit;

  SecurityService({FlutterSecureStorage storage = const FlutterSecureStorage()})
      : _storage = storage,
        _pinLimit = _AttemptLimit(storage, 'secure_pin_attempts'),
        _recoveryLimit = _AttemptLimit(storage, 'secure_recovery_attempts');

  /// Selesai setelah hitungan percobaan sebelumnya terbaca. Tunggu ini sebelum
  /// membaca [isLockedOut] dan [isRecoveryLockedOut].
  Future<void> get ready =>
      Future.wait([_pinLimit.loaded, _recoveryLimit.loaded]);

  int get failedAttempts => _pinLimit.failures;
  bool get isLockedOut => lockoutSecondsRemaining > 0;
  int get lockoutSecondsRemaining => _pinLimit.secondsLeft;

  /// Pesan untuk ditampilkan setelah [verifyPin] menolak PIN.
  String get wrongPinMessage {
    if (isLockedOut) return lockoutMessage(lockoutSecondsRemaining);
    final attemptsLeft = _AttemptLimit._firstDelayAt - failedAttempts;
    return 'PIN salah! Sisa percobaan: $attemptsLeft kali.';
  }

  static String lockoutMessage(int seconds) {
    final time = seconds > 60 ? '${(seconds / 60).ceil()} menit' : '$seconds detik';
    return 'Terlalu banyak percobaan salah. Coba lagi dalam $time.';
  }

  String _generateSalt([int length = 16]) {
    final rand = Random.secure();
    final values = List<int>.generate(length, (_) => rand.nextInt(256));
    return base64Url.encode(values);
  }

  String _hashPin(String pin, String salt) {
    final bytes = utf8.encode(pin + salt);
    return sha256.convert(bytes).toString();
  }

  /// Menyimpan PIN baru dalam bentuk SHA-256(PIN + salt). PIN asli tidak pernah disimpan.
  Future<void> savePin(String pin) async {
    final salt = _generateSalt();
    final hash = _hashPin(pin, salt);
    await _storage.write(key: _keyPinHash, value: hash);
    await _storage.write(key: _keyPinSalt, value: salt);
    await _pinLimit.loaded;
    await _pinLimit.clear();
  }

  /// Memverifikasi PIN input terhadap hash + salt yang tersimpan
  Future<bool> verifyPin(String pin) async {
    await _pinLimit.loaded;
    if (isLockedOut) return false;

    final storedHash = await _storage.read(key: _keyPinHash);
    final storedSalt = await _storage.read(key: _keyPinSalt);
    if (storedHash == null || storedSalt == null) return false;

    final isValid = _hashPin(pin, storedSalt) == storedHash;
    await (isValid ? _pinLimit.clear() : _pinLimit.recordFailure());
    return isValid;
  }

  /// Menghapus PIN dari secure storage
  Future<void> disablePin() async {
    await _storage.delete(key: _keyPinHash);
    await _storage.delete(key: _keyPinSalt);
    await _pinLimit.clear();
  }

  /// Memeriksa apakah PIN sudah tersimpan
  Future<bool> isPinConfigured() async {
    final hash = await _storage.read(key: _keyPinHash);
    final salt = await _storage.read(key: _keyPinSalt);
    return hash != null && salt != null;
  }

  static const String _keyRecoveryQ1 = 'secure_recovery_q1';
  static const String _keyRecoveryQ2 = 'secure_recovery_q2';
  static const String _keyRecoveryA1Hash = 'secure_recovery_a1_hash';
  static const String _keyRecoveryA1Salt = 'secure_recovery_a1_salt';
  static const String _keyRecoveryA2Hash = 'secure_recovery_a2_hash';
  static const String _keyRecoveryA2Salt = 'secure_recovery_a2_salt';

  int get failedRecoveryAttempts => _recoveryLimit.failures;
  bool get isRecoveryLockedOut => _recoveryLimit.secondsLeft > 0;

  /// Pesan untuk ditampilkan setelah [verifyRecoveryAnswers] menolak jawaban.
  String get wrongAnswerMessage {
    if (isRecoveryLockedOut) return lockoutMessage(_recoveryLimit.secondsLeft);
    final attemptsLeft = _AttemptLimit._firstDelayAt - failedRecoveryAttempts;
    return 'Jawaban salah! Sisa percobaan: $attemptsLeft kali.';
  }

  /// Normalisasi jawaban: huruf kecil dan spasi di tepi dihapus
  static String normalizeAnswer(String answer) {
    return answer.trim().toLowerCase();
  }

  /// Simpan 2 pertanyaan pemulihan dan hash + salt jawabannya
  Future<void> saveRecoveryQuestions({
    required String q1,
    required String a1,
    required String q2,
    required String a2,
  }) async {
    final salt1 = _generateSalt();
    final hash1 = _hashPin(normalizeAnswer(a1), salt1);

    final salt2 = _generateSalt();
    final hash2 = _hashPin(normalizeAnswer(a2), salt2);

    await _storage.write(key: _keyRecoveryQ1, value: q1.trim());
    await _storage.write(key: _keyRecoveryQ2, value: q2.trim());
    await _storage.write(key: _keyRecoveryA1Hash, value: hash1);
    await _storage.write(key: _keyRecoveryA1Salt, value: salt1);
    await _storage.write(key: _keyRecoveryA2Hash, value: hash2);
    await _storage.write(key: _keyRecoveryA2Salt, value: salt2);
    await _recoveryLimit.loaded;
    await _recoveryLimit.clear();
  }

  /// Mengambil daftar 2 pertanyaan pemulihan yang tersimpan (atau null jika belum dibuat)
  Future<List<String>?> getRecoveryQuestions() async {
    final q1 = await _storage.read(key: _keyRecoveryQ1);
    final q2 = await _storage.read(key: _keyRecoveryQ2);
    if (q1 == null || q2 == null || q1.isEmpty || q2.isEmpty) {
      return null;
    }
    return [q1, q2];
  }

  /// Verifikasi kedua jawaban pemulihan terhadap hash + salt
  Future<bool> verifyRecoveryAnswers({
    required String a1,
    required String a2,
  }) async {
    await _recoveryLimit.loaded;
    if (isRecoveryLockedOut) return false;

    final storedHash1 = await _storage.read(key: _keyRecoveryA1Hash);
    final storedSalt1 = await _storage.read(key: _keyRecoveryA1Salt);
    final storedHash2 = await _storage.read(key: _keyRecoveryA2Hash);
    final storedSalt2 = await _storage.read(key: _keyRecoveryA2Salt);

    if (storedHash1 == null ||
        storedSalt1 == null ||
        storedHash2 == null ||
        storedSalt2 == null) {
      return false;
    }

    final computed1 = _hashPin(normalizeAnswer(a1), storedSalt1);
    final computed2 = _hashPin(normalizeAnswer(a2), storedSalt2);

    final isCorrect = (computed1 == storedHash1) && (computed2 == storedHash2);
    await (isCorrect ? _recoveryLimit.clear() : _recoveryLimit.recordFailure());
    return isCorrect;
  }

  /// Hapus semua data keamanan (PIN dan Pertanyaan Pemulihan)
  Future<void> wipeAllSecurityData() async {
    await ready;
    _pinLimit.forget();
    _recoveryLimit.forget();
    try {
      await _storage.deleteAll();
    } catch (_) {
      // Penyimpanan aman ponsel bermasalah. PIN lama tetap tidak berlaku karena
      // pengaturan PIN ikut dihapus, dan PIN baru akan menimpanya.
    }
  }
}
