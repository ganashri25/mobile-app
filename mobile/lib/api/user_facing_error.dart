import 'dart:async';

import 'package:http/http.dart' as http;

import 'auth_api.dart';

String userFacingError(
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error is AuthApiException) {
    return error.message;
  }
  if (error is TimeoutException) {
    return 'The request took too long. Check your connection and try again.';
  }
  if (error is http.ClientException) {
    return 'Could not reach Familygrid. Check your connection and try again.';
  }
  if (error is FormatException) {
    return 'We couldn’t load that information. Please try again.';
  }
  return fallback;
}
