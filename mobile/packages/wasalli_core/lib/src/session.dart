import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

/// Session de l'utilisateur connecté. Le jeton JWT est conservé dans le stockage sécurisé du téléphone.
class Session extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();
  static const _kToken = 'wasalli.token';
  static const _kRole = 'wasalli.role';
  static const _kUserId = 'wasalli.userId';
  static const _kName = 'wasalli.name';

  String? _token;
  Role? _role;
  int? _userId;
  String? _fullName;

  String? get token => _token;
  Role? get role => _role;
  int? get userId => _userId;
  String? get fullName => _fullName;
  bool get isLoggedIn => _token != null;

  Future<void> load() async {
    try {
      _token = await _storage.read(key: _kToken);
      final role = await _storage.read(key: _kRole);
      _role = role == null ? null : Role.values.where((r) => r.name == role).firstOrNull;
      _userId = int.tryParse(await _storage.read(key: _kUserId) ?? '');
      _fullName = await _storage.read(key: _kName);
    } catch (_) {
      _token = null;
    }
    if (_role == null) _token = null;
    notifyListeners();
  }

  Future<void> save(AuthResponse r) async {
    _token = r.token;
    _role = r.role;
    _userId = r.userId;
    _fullName = r.fullName;
    try {
      await _storage.write(key: _kToken, value: r.token);
      await _storage.write(key: _kRole, value: r.role.name);
      await _storage.write(key: _kUserId, value: '${r.userId}');
      await _storage.write(key: _kName, value: r.fullName);
    } catch (_) {
      // stockage indisponible : la session reste valable en mémoire
    }
    notifyListeners();
  }

  Future<void> clear() async {
    _token = null;
    _role = null;
    _userId = null;
    _fullName = null;
    try {
      await _storage.deleteAll();
    } catch (_) {}
    notifyListeners();
  }
}
