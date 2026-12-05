import 'dart:convert';

import 'http_transport_stub.dart' if (dart.library.io) 'http_transport_io.dart';

/// HTTP response returned by a [FullRevenueHttpTransport].
class FullRevenueHttpResponse {
  /// HTTP status code (e.g. 200, 201, 404).
  final int statusCode;

  /// Raw UTF-8 response body.
  final String body;

  /// Lowercase response headers.
  final Map<String, String> headers;

  const FullRevenueHttpResponse({
    required this.statusCode,
    required this.body,
    this.headers = const <String, String>{},
  });

  /// Whether [statusCode] is in the 2xx range.
  bool get isSuccessful => statusCode >= 200 && statusCode < 300;
}

/// Pluggable HTTP transport used by FullRevenue clients.
///
/// Defaults to `dart:io` [HttpClient] on mobile/desktop/VM, and can be replaced
/// in unit tests or on web with any custom implementation.
typedef FullRevenueHttpTransport =
    Future<FullRevenueHttpResponse> Function({
      required String method,
      required Uri uri,
      Map<String, String>? headers,
      String? body,
    });

/// Exception thrown when a FullRevenue HTTP endpoint returns a non-2xx status
/// or an invalid JSON payload.
class FullRevenueHttpException implements Exception {
  final int statusCode;
  final String message;
  final String? body;
  final Uri? uri;

  const FullRevenueHttpException({
    required this.statusCode,
    required this.message,
    this.body,
    this.uri,
  });

  @override
  String toString() =>
      'FullRevenueHttpException(statusCode: $statusCode, message: $message'
      '${uri != null ? ', uri: $uri' : ''})';
}

/// Default HTTP transport for FullRevenue requests.
Future<FullRevenueHttpResponse> defaultFullRevenueHttpTransport({
  required String method,
  required Uri uri,
  Map<String, String>? headers,
  String? body,
}) => platformFullRevenueHttpTransport(
  method: method,
  uri: uri,
  headers: headers,
  body: body,
);

/// Strips whitespace and trailing slashes from a FullRevenue base URL.
String normalizeFullRevenueBaseUrl(String baseUrl) {
  var trimmed = baseUrl.trim();
  while (trimmed.endsWith('/')) {
    trimmed = trimmed.substring(0, trimmed.length - 1);
  }
  return trimmed;
}

/// Decodes a JSON object response, throwing [FullRevenueHttpException] on
/// HTTP failure or malformed JSON.
Map<String, dynamic> decodeFullRevenueJsonObject(
  FullRevenueHttpResponse response,
  Uri uri,
) {
  if (!response.isSuccessful) {
    var message = 'FullRevenue request failed with HTTP ${response.statusCode}';
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final serverMsg = decoded['message'] ?? decoded['error'];
          if (serverMsg is String && serverMsg.isNotEmpty) {
            message = serverMsg;
          }
        }
      } catch (_) {
        // Keep default status message when body is not JSON.
      }
    }
    throw FullRevenueHttpException(
      statusCode: response.statusCode,
      message: message,
      body: response.body,
      uri: uri,
    );
  }
  try {
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw FullRevenueHttpException(
      statusCode: response.statusCode,
      message: 'Expected a JSON object response from FullRevenue.',
      body: response.body,
      uri: uri,
    );
  } on FormatException catch (e) {
    throw FullRevenueHttpException(
      statusCode: response.statusCode,
      message: 'Failed to parse JSON response: ${e.message}',
      body: response.body,
      uri: uri,
    );
  }
}

/// Shared active connection state populated by `FullRevenueConnect.configureDynamic`.
///
/// Kept in this internal module so `FullRevenueOnboardings` and
/// `FullRevenueLinks` can default to the active instance without circular
/// dependencies.
class FullRevenueActiveConnection {
  FullRevenueActiveConnection._();

  static String? baseUrl;
  static String? apiKey;
  static FullRevenueHttpTransport? transport;

  static void set({
    required String baseUrl,
    required String apiKey,
    FullRevenueHttpTransport? transport,
  }) {
    FullRevenueActiveConnection.baseUrl = normalizeFullRevenueBaseUrl(baseUrl);
    FullRevenueActiveConnection.apiKey = apiKey;
    FullRevenueActiveConnection.transport = transport;
  }

  static void clear() {
    baseUrl = null;
    apiKey = null;
    transport = null;
  }
}
