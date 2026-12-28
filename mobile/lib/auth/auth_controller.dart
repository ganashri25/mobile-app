import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/auth_api.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    AuthApi? api,
    FlutterSecureStorage? storage,
  })  : _api = api ?? AuthApi(),
        _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'familygrid_access_token';

  final AuthApi _api;
  final FlutterSecureStorage _storage;

  bool _initialized = false;
  String? _token;
  UserProfile? _user;

  bool get initialized => _initialized;
  bool get isAuthenticated => _token != null;
  String? get token => _token;
  UserProfile? get user => _user;

  Future<void> initialize() async {
    try {
      final storedToken = await _storage.read(key: _tokenKey);
      if (storedToken != null) {
        try {
          final profile = await _api.profile(storedToken);
          _token = storedToken;
          _user = profile;
        } on AuthApiException catch (error) {
          if (error.statusCode == 401) {
            await _storage.delete(key: _tokenKey);
          } else {
            _token = storedToken;
          }
        } on Exception {
          _token = storedToken;
        }
      }
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> signUp({
    required String email,
    required String displayName,
    required String password,
  }) async {
    final result = await _api.register(
      email: email,
      displayName: displayName,
      password: password,
    );
    await _save(result);
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final result = await _api.login(email: email, password: password);
    await _save(result);
  }

  Future<String?> signOut() async {
    final currentToken = _token;
    var serverRevoked = currentToken == null;
    if (currentToken != null) {
      try {
        await _api.logout(currentToken);
        serverRevoked = true;
      } on AuthApiException catch (error) {
        serverRevoked = error.statusCode == 401;
      } on Exception {
        serverRevoked = false;
      }
    }

    try {
      await _storage.delete(key: _tokenKey);
    } on Exception {
      _token = null;
      _user = null;
      notifyListeners();
      rethrow;
    }
    _token = null;
    _user = null;
    notifyListeners();

    return serverRevoked
        ? null
        : 'Signed out on this device, but server revocation failed. The token expires within one hour.';
  }

  Future<String> requestPasswordReset(String email) =>
      _api.requestPasswordReset(email);

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) =>
      _api.resetPassword(token: token, newPassword: newPassword);

  Future<void> clearExpiredSession() async {
    try {
      await _storage.delete(key: _tokenKey);
    } finally {
      _token = null;
      _user = null;
      notifyListeners();
    }
  }

  Future<void> _save(AuthResponse response) async {
    await _storage.write(key: _tokenKey, value: response.accessToken);
    _token = response.accessToken;
    _user = response.user;
    notifyListeners();
  }
}

final authController = AuthController();
