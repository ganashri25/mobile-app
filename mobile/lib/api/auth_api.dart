import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
  });

  final int id;
  final String email;
  final String displayName;

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] as num).toInt(),
        email: json['email'] as String,
        displayName: json['displayName'] as String,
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

  Future<void> logout(String token) async {
    final uri = Uri.parse('$_baseUrl/api/auth/logout');
    final response = await _client
        .post(uri, headers: _headers(token: token))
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
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic> && body['message'] is String) {
        return AuthApiException(
          body['message'] as String,
          statusCode: response.statusCode,
        );
      }
    } on FormatException {
      // Use the status below when the API did not return JSON.
    }
    return AuthApiException(
      'Familygrid returned HTTP ${response.statusCode}.',
      statusCode: response.statusCode,
    );
  }
}
