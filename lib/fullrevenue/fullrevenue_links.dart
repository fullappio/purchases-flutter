import 'dart:async';
import 'dart:convert';

import 'fullrevenue_http.dart';

/// Optional privacy-preserving device signals sent on first launch for
/// deferred deep link matching when consent is granted.
class DeviceLinkSignals {
  final String? ip;
  final String? platform;
  final String? osVersion;
  final String? language;
  final String? timezone;

  const DeviceLinkSignals({
    this.ip,
    this.platform,
    this.osVersion,
    this.language,
    this.timezone,
  });

  factory DeviceLinkSignals.fromJson(Map<String, dynamic> json) =>
      DeviceLinkSignals(
        ip: json['ip'] as String?,
        platform: json['platform'] as String?,
        osVersion: json['os_version'] as String?,
        language: json['language'] as String?,
        timezone: json['timezone'] as String?,
      );

  Map<String, dynamic> toJson() => {
    if (ip != null) 'ip': ip,
    if (platform != null) 'platform': platform,
    if (osVersion != null) 'os_version': osVersion,
    if (language != null) 'language': language,
    if (timezone != null) 'timezone': timezone,
  };
}

/// A FullRevenue deep link returned by `/v1/links/resolve` or
/// `/v1/links/create`.
class FullRevenueDeepLink {
  final String id;
  final String slug;
  final String shortUrl;
  final String name;
  final String routePath;
  final Map<String, dynamic> payload;
  final Map<String, String?> utm;
  final Map<String, String?> og;
  final Map<String, String?> fallbacks;
  final String? referrerAppUserId;

  const FullRevenueDeepLink({
    required this.id,
    required this.slug,
    required this.shortUrl,
    required this.name,
    required this.routePath,
    this.payload = const <String, dynamic>{},
    this.utm = const <String, String?>{},
    this.og = const <String, String?>{},
    this.fallbacks = const <String, String?>{},
    this.referrerAppUserId,
  });

  factory FullRevenueDeepLink.fromJson(Map<String, dynamic> json) =>
      FullRevenueDeepLink(
        id: json['id']?.toString() ?? '',
        slug: json['slug']?.toString() ?? '',
        shortUrl: json['short_url']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        routePath: json['route_path']?.toString() ?? '/',
        payload: json['payload'] is Map
            ? Map<String, dynamic>.from(json['payload'] as Map)
            : const <String, dynamic>{},
        utm: _asNullableStringMap(json['utm']),
        og: _asNullableStringMap(json['og']),
        fallbacks: _asNullableStringMap(json['fallbacks']),
        referrerAppUserId: json['referrer_app_user_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'short_url': shortUrl,
    'name': name,
    'route_path': routePath,
    'payload': payload,
    'utm': utm,
    'og': og,
    'fallbacks': fallbacks,
    'referrer_app_user_id': referrerAppUserId,
  };
}

/// Resolution result returned by `POST /v1/links/resolve`.
class DeepLinkResolution {
  final bool matched;
  final String? matchType;
  final bool isDeferred;
  final String? clickId;
  final FullRevenueDeepLink? deepLink;
  final Map<String, String>? syncedAttributes;

  const DeepLinkResolution({
    required this.matched,
    this.matchType,
    this.isDeferred = false,
    this.clickId,
    this.deepLink,
    this.syncedAttributes,
  });

  factory DeepLinkResolution.fromJson(Map<String, dynamic> json) {
    final rawLink = json['deep_link'];
    final rawAttrs = json['synced_attributes'];
    Map<String, String>? syncedAttrs;
    if (rawAttrs is Map) {
      syncedAttrs = <String, String>{};
      rawAttrs.forEach((key, value) {
        if (value != null) {
          syncedAttrs![key.toString()] = value.toString();
        }
      });
    }

    return DeepLinkResolution(
      matched: json['matched'] as bool? ?? false,
      matchType: json['match_type'] as String?,
      isDeferred: json['is_deferred'] as bool? ?? false,
      clickId: json['click_id'] as String?,
      deepLink: rawLink is Map
          ? FullRevenueDeepLink.fromJson(Map<String, dynamic>.from(rawLink))
          : null,
      syncedAttributes: syncedAttrs,
    );
  }
}

/// Client for FullRevenue's Grovs-style Deep Links & First-Party Attribution
/// API (`/v1/links/resolve` and `/v1/links/create`).
class FullRevenueLinks {
  final String? _baseUrl;
  final String? _apiKey;
  final FullRevenueHttpTransport? _transport;

  bool _consentEnabled = true;
  final StreamController<DeepLinkResolution> _linkController =
      StreamController<DeepLinkResolution>.broadcast();

  /// Creates a deep links client.
  ///
  /// When [baseUrl] or [apiKey] are omitted, the active connection configured
  /// via `FullRevenueConnect.configureDynamic` is used.
  FullRevenueLinks({
    String? baseUrl,
    String? apiKey,
    FullRevenueHttpTransport? transport,
    bool consentEnabled = true,
  }) : _baseUrl = baseUrl != null ? normalizeFullRevenueBaseUrl(baseUrl) : null,
       _apiKey = apiKey,
       _transport = transport,
       _consentEnabled = consentEnabled;

  /// Whether probabilistic / attribution consent is enabled (default `true`).
  bool get consentEnabled => _consentEnabled;

  /// Updates the GDPR / tracking consent flag sent with `/v1/links/resolve`.
  // ignore: use_setters_to_change_properties
  void setConsentEnabled(bool enabled) {
    _consentEnabled = enabled;
  }

  /// Broadcast stream emitting every matched [DeepLinkResolution].
  Stream<DeepLinkResolution> get onLink => _linkController.stream;

  /// Extracts `fr_click_id` from a Google Play Install Referrer query string.
  static String? extractClickIdFromPlayReferrer(String referrer) {
    final trimmed = referrer.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final query = trimmed.startsWith('?') ? trimmed.substring(1) : trimmed;
    for (final segment in query.split('&')) {
      if (segment.isEmpty) {
        continue;
      }
      final eqIndex = segment.indexOf('=');
      if (eqIndex <= 0) {
        continue;
      }
      final rawKey = segment.substring(0, eqIndex);
      final rawVal = segment.substring(eqIndex + 1);
      final key = _safeDecodeQueryComponent(rawKey);
      if (key == 'fr_click_id') {
        final val = _safeDecodeQueryComponent(rawVal).trim();
        return val.isEmpty ? null : val;
      }
    }
    return null;
  }

  String get _resolvedBaseUrl {
    final value = _baseUrl ?? FullRevenueActiveConnection.baseUrl;
    if (value == null || value.isEmpty) {
      throw StateError(
        'FullRevenue baseUrl is not configured. Call '
        'FullRevenueConnect.configureDynamic() or pass baseUrl explicitly.',
      );
    }
    return value;
  }

  String get _resolvedApiKey {
    final value = _apiKey ?? FullRevenueActiveConnection.apiKey;
    if (value == null || value.isEmpty) {
      throw StateError(
        'FullRevenue apiKey is not configured. Call '
        'FullRevenueConnect.configureDynamic() or pass apiKey explicitly.',
      );
    }
    return value;
  }

  FullRevenueHttpTransport get _resolvedTransport =>
      _transport ??
      FullRevenueActiveConnection.transport ??
      defaultFullRevenueHttpTransport;

  /// Resolves a direct Universal/App Link or deferred install link via
  /// `POST <baseUrl>/v1/links/resolve`.
  ///
  /// Matched resolutions are automatically emitted on [onLink].
  Future<DeepLinkResolution> resolveLink({
    String? url,
    String? playInstallReferrer,
    String? clickId,
    String? clipboardToken,
    String? appUserId,
    DeviceLinkSignals? device,
    bool isFirstLaunch = false,
  }) async {
    final uri = Uri.parse('$_resolvedBaseUrl/v1/links/resolve');
    final body = <String, dynamic>{
      if (url != null) 'url': url,
      if (playInstallReferrer != null)
        'play_install_referrer': playInstallReferrer,
      if (clickId != null) 'click_id': clickId,
      if (clipboardToken != null) 'clipboard_token': clipboardToken,
      if (appUserId != null) 'app_user_id': appUserId,
      if (device != null) 'device': device.toJson(),
      'is_first_launch': isFirstLaunch,
      'consent_enabled': _consentEnabled,
    };

    final response = await _resolvedTransport(
      method: 'POST',
      uri: uri,
      headers: {
        'Authorization': 'Bearer $_resolvedApiKey',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(body),
    );
    final decoded = decodeFullRevenueJsonObject(response, uri);
    final resolution = DeepLinkResolution.fromJson(decoded);
    if (resolution.matched && !_linkController.isClosed) {
      _linkController.add(resolution);
    }
    return resolution;
  }

  /// Dynamically creates a short deep link (e.g. for user referrals or share
  /// sheets) via `POST <baseUrl>/v1/links/create`.
  Future<FullRevenueDeepLink> createLink({
    String? slug,
    String? name,
    String routePath = '/',
    Map<String, dynamic>? payload,
    String? utmSource,
    String? utmMedium,
    String? utmCampaign,
    String? ogTitle,
    String? ogDescription,
    String? ogImageUrl,
    String? iosFallbackUrl,
    String? androidFallbackUrl,
    String? webFallbackUrl,
    String? referrerAppUserId,
  }) async {
    final uri = Uri.parse('$_resolvedBaseUrl/v1/links/create');
    final body = <String, dynamic>{
      if (slug != null) 'slug': slug,
      if (name != null) 'name': name,
      'route_path': routePath,
      if (payload != null) 'payload': payload,
      if (utmSource != null) 'utm_source': utmSource,
      if (utmMedium != null) 'utm_medium': utmMedium,
      if (utmCampaign != null) 'utm_campaign': utmCampaign,
      if (ogTitle != null) 'og_title': ogTitle,
      if (ogDescription != null) 'og_description': ogDescription,
      if (ogImageUrl != null) 'og_image_url': ogImageUrl,
      if (iosFallbackUrl != null) 'ios_fallback_url': iosFallbackUrl,
      if (androidFallbackUrl != null)
        'android_fallback_url': androidFallbackUrl,
      if (webFallbackUrl != null) 'web_fallback_url': webFallbackUrl,
      if (referrerAppUserId != null) 'referrer_app_user_id': referrerAppUserId,
    };

    final response = await _resolvedTransport(
      method: 'POST',
      uri: uri,
      headers: {
        'Authorization': 'Bearer $_resolvedApiKey',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(body),
    );
    final decoded = decodeFullRevenueJsonObject(response, uri);
    return FullRevenueDeepLink.fromJson(decoded);
  }

  /// Closes the [onLink] broadcast stream controller.
  Future<void> dispose() => _linkController.close();
}

String _safeDecodeQueryComponent(String input) {
  try {
    return Uri.decodeQueryComponent(input);
  } catch (_) {
    return input;
  }
}

Map<String, String?> _asNullableStringMap(dynamic value) {
  if (value is! Map) {
    return const <String, String?>{};
  }
  final out = <String, String?>{};
  value.forEach((key, val) {
    out[key.toString()] = val?.toString();
  });
  return out;
}
