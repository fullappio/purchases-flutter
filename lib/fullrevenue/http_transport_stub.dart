import 'fullrevenue_http.dart';

/// Fallback transport used on platforms without `dart:io` (e.g. web).
///
/// Pass a custom [FullRevenueHttpTransport] when running on platforms where
/// `dart:io` [HttpClient] is unavailable.
Future<FullRevenueHttpResponse> platformFullRevenueHttpTransport({
  required String method,
  required Uri uri,
  Map<String, String>? headers,
  String? body,
}) => Future<FullRevenueHttpResponse>.error(
  UnsupportedError(
    'Default FullRevenue HTTP transport requires dart:io. '
    'Provide a custom FullRevenueHttpTransport on this platform.',
  ),
);
