import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  static String userMessageForStatus(int statusCode, {String? code}) {
    if (code == 'invalid_credentials') {
      return 'Email or password is incorrect.';
    }
    if (code == 'invalid_current_password') {
      return 'Current password is incorrect.';
    }
    if (code == 'password_unchanged') {
      return 'Choose a new password different from your current password.';
    }
    return switch (statusCode) {
        400 || 422 => 'Please check your information and try again.',
        401 => 'Please sign in again to continue.',
        403 => 'You don’t have permission to do that.',
        404 => 'That information is no longer available.',
        409 => 'That information has changed or already exists. Please refresh and try again.',
        429 => 'Too many attempts. Please wait a moment and try again.',
        >= 500 => 'We’re having trouble right now. Please try again later.',
        _ => 'We couldn’t complete that request. Please try again.',
      };
  }

  @override
  String toString() => message;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    this.createdAt = '',
    this.updatedAt = '',
  });

  final int id;
  final String email;
  final String displayName;
  final String createdAt;
  final String updatedAt;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] as num).toInt(),
        email: json['email'] as String,
        displayName: json['displayName'] as String,
        createdAt: json['createdAt'] as String? ?? '',
        updatedAt: json['updatedAt'] as String? ?? '',
      );
}

class UserSettings {
  const UserSettings({
    this.notificationsEnabled = true,
    this.emailNotifications = true,
    this.measurementUnit = 'cm',
    this.themeMode = 'system',
    this.updatedAt = '',
  });

  final bool notificationsEnabled;
  final bool emailNotifications;
  final String measurementUnit;
  final String themeMode;
  final String updatedAt;

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
        emailNotifications: json['emailNotifications'] as bool? ?? true,
        measurementUnit: json['measurementUnit'] as String? ?? 'cm',
        themeMode: json['themeMode'] as String? ?? 'system',
        updatedAt: json['updatedAt'] as String? ?? '',
      );
}

class AuthResponse {
  const AuthResponse({required this.accessToken, required this.user});

  final String accessToken;
  final UserProfile user;

  factory AuthResponse.fromJson(Map<String, dynamic> json) => AuthResponse(
        accessToken: json['accessToken'] as String,
        user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class AuthApi {
  AuthApi({http.Client? client}) : _client = client ?? http.Client();

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  final http.Client _client;

  Future<AuthResponse> register({
    required String email,
    required String displayName,
    required String password,
  }) async {
    final json = await _send(
      'POST',
      '/api/auth/register',
      body: {
        'email': email,
        'displayName': displayName,
        'password': password,
      },
    );
    return AuthResponse.fromJson(json);
  }

  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final json = await _send(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    return AuthResponse.fromJson(json);
  }

  Future<UserProfile> profile(String token) async {
    final json = await _send('GET', '/api/users/me', token: token);
    return UserProfile.fromJson(json);
  }

  Future<UserSettings> getSettings(String token) async {
    final json = await _send('GET', '/api/users/me/settings', token: token);
    return UserSettings.fromJson(json);
  }

  Future<UserSettings> updateSettings({
    required String token,
    bool? notificationsEnabled,
    bool? emailNotifications,
    String? measurementUnit,
    String? themeMode,
  }) async {
    final body = <String, Object?>{
      if (notificationsEnabled != null)
        'notificationsEnabled': notificationsEnabled,
      if (emailNotifications != null) 'emailNotifications': emailNotifications,
      if (measurementUnit != null) 'measurementUnit': measurementUnit,
      if (themeMode != null) 'themeMode': themeMode,
    };
    final json = await _send(
      'PATCH',
      '/api/users/me/settings',
      token: token,
      body: body,
    );
    return UserSettings.fromJson(json);
  }

  Future<UserProfile> updateProfile({
    required String token,
    required String displayName,
  }) async {
    final json = await _send(
      'PATCH',
      '/api/users/me',
      token: token,
      body: {'displayName': displayName},
    );
    return UserProfile.fromJson(json);
  }

  Future<String> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    final json = await _send(
      'POST',
      '/api/users/me/password',
      token: token,
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    return json['message'] as String;
  }

  Future<void> logout(String token) async {
    final uri = Uri.parse('$_baseUrl/api/auth/logout');
    final response = await _client
        .post(uri, headers: _headers(token: token))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _error(response);
    }
  }

  Future<void> deleteAccount(String token) async {
    final uri = Uri.parse('$_baseUrl/api/users/me');
    final response = await _client
        .delete(uri, headers: _headers(token: token))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _error(response);
    }
  }

  Future<String> requestPasswordReset(String email) async {
    final json = await _send(
      'POST',
      '/api/auth/forgot-password',
      body: {'email': email},
    );
    return json['message'] as String;
  }

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final json = await _send(
      'POST',
      '/api/auth/reset-password',
      body: {'token': token, 'newPassword': newPassword},
    );
    return json['message'] as String;
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final headers = _headers(token: token);
    final response = switch (method) {
      'GET' => await _client.get(uri, headers: headers).timeout(
            const Duration(seconds: 10),
          ),
      'POST' => await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 10)),
      'PATCH' => await _client
          .patch(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 10)),
      _ => throw ArgumentError.value(method, 'method'),
    };
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _error(response);
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The API returned an unexpected response.');
    }
    return decoded;
  }

  Map<String, String> _headers({String? token}) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  AuthApiException _error(http.Response response) {
    String? code;
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body['code'] is String) {
        code = body['code'] as String;
      }
    } on FormatException {
      // The status code still provides a safe user-facing message.
    }
    return AuthApiException(
      AuthApiException.userMessageForStatus(response.statusCode, code: code),
      statusCode: response.statusCode,
      code: code,
    );
  }
}
