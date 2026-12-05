import 'dart:convert';
import 'dart:io';

import 'fullrevenue_http.dart';

/// Default `dart:io` HTTP transport backed by [HttpClient].
Future<FullRevenueHttpResponse> platformFullRevenueHttpTransport({
  required String method,
  required Uri uri,
  Map<String, String>? headers,
  String? body,
}) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(method.toUpperCase(), uri);
    if (headers != null) {
      headers.forEach((key, value) {
        request.headers.set(key, value);
      });
    }
    if (body != null) {
      final bytes = utf8.encode(body);
      request.headers.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close();
    final responseBody = await response.transform(utf8.decoder).join();
    final responseHeaders = <String, String>{};
    response.headers.forEach((name, values) {
      responseHeaders[name.toLowerCase()] = values.join(', ');
    });
    return FullRevenueHttpResponse(
      statusCode: response.statusCode,
      body: responseBody,
      headers: responseHeaders,
    );
  } finally {
    client.close();
  }
}
