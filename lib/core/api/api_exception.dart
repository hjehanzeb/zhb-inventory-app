import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;

  static ApiException fromDio(Object error) {
    if (error is DioException) {
      final code = error.response?.statusCode;
      final data = error.response?.data;
      String msg = 'Network error. Please try again.';
      if (data is Map) {
        final err = data['error'] ?? data['message'];
        if (err is String && err.isNotEmpty) msg = err;
      } else if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout) {
        msg = 'Cannot reach the server. Check your connection.';
      }
      return ApiException(msg, statusCode: code);
    }
    return ApiException('Unexpected error: $error');
  }
}
