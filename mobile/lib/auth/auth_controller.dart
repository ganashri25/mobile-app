import 'package:flutter/material.dart';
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
  UserSettings _settings = const UserSettings();

  bool get initialized => _initialized;
  bool get isAuthenticated => _token != null;
  String? get token => _token;
  UserProfile? get user => _user;
  UserSettings get settings => _settings;

  ThemeMode get themeMode => switch (_settings.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> initialize() async {
    try {
      final storedToken = await _storage.read(key: _tokenKey);
      if (storedToken != null) {
        try {
          final profile = await _api.profile(storedToken);
          _token = storedToken;
          _user = profile;
          try {
            _settings = await _api.getSettings(storedToken);
          } on Exception {
            _settings = const UserSettings();
          }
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
      _settings = const UserSettings();
      notifyListeners();
      rethrow;
    }
    _token = null;
    _user = null;
    _settings = const UserSettings();
    notifyListeners();

    return serverRevoked
        ? null
        : 'Signed out on this device, but server revocation failed. The token expires within one hour.';
  }

  Future<UserProfile> refreshProfile() async {
    final currentToken = _token;
    if (currentToken == null) {
      throw StateError('Sign in before loading your profile.');
    }
    try {
      final profile = await _api.profile(currentToken);
      _user = profile;
      notifyListeners();
      return profile;
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await clearExpiredSession();
      }
      rethrow;
    }
  }

  Future<UserProfile> updateProfile(String displayName) async {
    final currentToken = _token;
    if (currentToken == null) {
      throw StateError('Sign in before updating your profile.');
    }
    try {
      final updated = await _api.updateProfile(
        token: currentToken,
        displayName: displayName,
      );
      _user = updated;
      notifyListeners();
      return updated;
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await clearExpiredSession();
      }
      rethrow;
    }
  }

  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final currentToken = _token;
    if (currentToken == null) {
      throw StateError('Sign in before changing your password.');
    }
    try {
      return await _api.changePassword(
        token: currentToken,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401 && error.code != 'invalid_current_password') {
        await clearExpiredSession();
      }
      rethrow;
    }
  }

  Future<void> deleteAccount() async {
    final currentToken = _token;
    if (currentToken == null) {
      throw StateError('Sign in before deleting your account.');
    }
    try {
      await _api.deleteAccount(currentToken);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await clearExpiredSession();
      }
      rethrow;
    }
    await clearExpiredSession();
  }

  Future<String> requestPasswordReset(String email) =>
      _api.requestPasswordReset(email);

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) =>
      _api.resetPassword(token: token, newPassword: newPassword);

  Future<UserSettings> refreshSettings() async {
    final currentToken = _token;
    if (currentToken == null) {
      throw StateError('Sign in before loading your settings.');
    }
    try {
      final loaded = await _api.getSettings(currentToken);
      _settings = loaded;
      notifyListeners();
      return loaded;
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await clearExpiredSession();
      }
      rethrow;
    }
  }

  Future<UserSettings> updateSettings({
    bool? notificationsEnabled,
    bool? emailNotifications,
    String? measurementUnit,
    String? themeMode,
  }) async {
    final currentToken = _token;
    if (currentToken == null) {
      throw StateError('Sign in before updating your settings.');
    }
    try {
      final updated = await _api.updateSettings(
        token: currentToken,
        notificationsEnabled: notificationsEnabled,
        emailNotifications: emailNotifications,
        measurementUnit: measurementUnit,
        themeMode: themeMode,
      );
      _settings = updated;
      notifyListeners();
      return updated;
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await clearExpiredSession();
      }
      rethrow;
    }
  }

  Future<void> clearExpiredSession() async {
    try {
      await _storage.delete(key: _tokenKey);
    } finally {
      _token = null;
      _user = null;
      _settings = const UserSettings();
      notifyListeners();
    }
  }

  Future<void> _save(AuthResponse response) async {
    await _storage.write(key: _tokenKey, value: response.accessToken);
    _token = response.accessToken;
    _user = response.user;
    try {
      _settings = await _api.getSettings(response.accessToken);
    } on Exception {
      _settings = const UserSettings();
    }
    notifyListeners();
  }
}

final authController = AuthController();
