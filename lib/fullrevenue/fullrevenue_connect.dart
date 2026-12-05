import '../purchases_flutter.dart';

/// Public discovery manifest returned by `GET /.well-known/fullrevenue.json`.
class FullRevenueInstance {
  final String name;
  final String version;
  final String edition;
  final String apiBaseUrl;
  final String sdkProxyUrl;
  final String? signingKeyUrl;
  final String? signingKeyPublic;
  final String? oauthMetadataUrl;
  final String? connectUrl;
  final Map<String, bool> features;

  const FullRevenueInstance({
    required this.name,
    required this.version,
    required this.edition,
    required this.apiBaseUrl,
    required this.sdkProxyUrl,
    this.signingKeyUrl,
    this.signingKeyPublic,
    this.oauthMetadataUrl,
    this.connectUrl,
    this.features = const <String, bool>{},
  });

  factory FullRevenueInstance.fromJson(
    Map<String, dynamic> json, {
    String? fallbackBaseUrl,
  }) {
    final fallback = fallbackBaseUrl != null
        ? normalizeFullRevenueBaseUrl(fallbackBaseUrl)
        : '';
    final rawApiBase = (json['api_base_url'] as String?)?.trim();
    final rawProxy = (json['sdk_proxy_url'] as String?)?.trim();
    final apiBaseUrl = (rawApiBase != null && rawApiBase.isNotEmpty)
        ? normalizeFullRevenueBaseUrl(rawApiBase)
        : fallback;
    final sdkProxyUrl = (rawProxy != null && rawProxy.isNotEmpty)
        ? normalizeFullRevenueBaseUrl(rawProxy)
        : apiBaseUrl;

    final rawFeatures = json['features'];
    final features = <String, bool>{};
    if (rawFeatures is Map) {
      rawFeatures.forEach((key, value) {
        if (value is bool) {
          features[key.toString()] = value;
        }
      });
    }

    return FullRevenueInstance(
      name: json['name']?.toString() ?? 'FullRevenue',
      version: json['version']?.toString() ?? '1.0',
      edition: json['edition']?.toString() ?? 'oss',
      apiBaseUrl: apiBaseUrl,
      sdkProxyUrl: sdkProxyUrl,
      signingKeyUrl: json['signing_key_url'] as String?,
      signingKeyPublic: json['signing_key_public'] as String?,
      oauthMetadataUrl: json['oauth_metadata_url'] as String?,
      connectUrl: json['connect_url'] as String?,
      features: features,
    );
  }

  /// Whether this instance advertises onboarding support.
  bool get supportsOnboardings => features['onboardings'] ?? false;

  /// Whether this instance advertises deep links support.
  bool get supportsDeepLinks => features['deep_links'] ?? false;

  /// Whether this instance advertises paywalls support.
  bool get supportsPaywalls => features['paywalls'] ?? false;

  Map<String, dynamic> toJson() => {
    'object': 'fullrevenue_instance',
    'name': name,
    'version': version,
    'edition': edition,
    'api_base_url': apiBaseUrl,
    'sdk_proxy_url': sdkProxyUrl,
    'signing_key_url': signingKeyUrl,
    'signing_key_public': signingKeyPublic,
    'oauth_metadata_url': oauthMetadataUrl,
    'connect_url': connectUrl,
    'features': features,
  };
}

/// Independent FullRevenue client bound to a specific [baseUrl] and [apiKey].
///
/// Use [FullRevenueClient] directly when an app communicates with multiple
/// FullRevenue Cloudflare instances or projects concurrently.
class FullRevenueClient {
  final String baseUrl;
  final String apiKey;
  final FullRevenueHttpTransport transport;

  FullRevenueOnboardings? _onboardings;
  FullRevenueLinks? _links;

  FullRevenueClient({
    required String baseUrl,
    required this.apiKey,
    FullRevenueHttpTransport? transport,
  }) : baseUrl = normalizeFullRevenueBaseUrl(baseUrl),
       transport = transport ?? defaultFullRevenueHttpTransport;

  /// Onboardings client bound to this instance and project API key.
  FullRevenueOnboardings get onboardings =>
      _onboardings ??= FullRevenueOnboardings(
        baseUrl: baseUrl,
        apiKey: apiKey,
        transport: transport,
      );

  /// Deep links & attribution client bound to this instance and project API key.
  FullRevenueLinks get links => _links ??= FullRevenueLinks(
    baseUrl: baseUrl,
    apiKey: apiKey,
    transport: transport,
  );

  /// Discovers metadata and capabilities for this client's [baseUrl].
  Future<FullRevenueInstance> discover() =>
      FullRevenueConnect.discover(baseUrl, transport: transport);
}

/// Dynamic Multi-Instance discovery and configuration entry point.
class FullRevenueConnect {
  FullRevenueConnect._();

  static FullRevenueInstance? _activeInstance;
  static FullRevenueClient? _activeClient;

  /// The most recently discovered and configured [FullRevenueInstance].
  static FullRevenueInstance? get activeInstance => _activeInstance;

  /// The active [FullRevenueClient] created by [configureDynamic].
  static FullRevenueClient? get activeClient => _activeClient;

  /// Active FullRevenue API base URL, if configured via [configureDynamic].
  static String? get activeBaseUrl => FullRevenueActiveConnection.baseUrl;

  /// Active FullRevenue SDK API key, if configured via [configureDynamic].
  static String? get activeApiKey => FullRevenueActiveConnection.apiKey;

  /// Convenience accessor for the active instance's [FullRevenueOnboardings].
  static FullRevenueOnboardings get onboardings {
    final client = _activeClient;
    if (client == null) {
      throw StateError(
        'FullRevenueConnect is not configured. Call '
        'FullRevenueConnect.configureDynamic() first.',
      );
    }
    return client.onboardings;
  }

  /// Convenience accessor for the active instance's [FullRevenueLinks].
  static FullRevenueLinks get links {
    final client = _activeClient;
    if (client == null) {
      throw StateError(
        'FullRevenueConnect is not configured. Call '
        'FullRevenueConnect.configureDynamic() first.',
      );
    }
    return client.links;
  }

  /// Clears stored active instance state (useful for switching or testing).
  static void reset() {
    _activeInstance = null;
    _activeClient = null;
    FullRevenueActiveConnection.clear();
  }

  /// Fetches `GET <baseUrl>/.well-known/fullrevenue.json` to discover a
  /// FullRevenue instance's proxy URL, signing key, and supported features.
  static Future<FullRevenueInstance> discover(
    String baseUrl, {
    FullRevenueHttpTransport? transport,
  }) async {
    final normalized = normalizeFullRevenueBaseUrl(baseUrl);
    final uri = Uri.parse('$normalized/.well-known/fullrevenue.json');
    final send = transport ?? defaultFullRevenueHttpTransport;
    final response = await send(
      method: 'GET',
      uri: uri,
      headers: const {'Accept': 'application/json'},
    );
    final decoded = decodeFullRevenueJsonObject(response, uri);
    return FullRevenueInstance.fromJson(decoded, fallbackBaseUrl: normalized);
  }

  /// Dynamically discovers [baseUrl], sets `Purchases.setProxyURL`, configures
  /// `Purchases.configure`, and stores the active connection for
  /// [FullRevenueOnboardings] and [FullRevenueLinks].
  ///
  /// Calling this again with a different [baseUrl] / [apiKey] switches the
  /// active FullRevenue instance cleanly.
  static Future<FullRevenueInstance> configureDynamic({
    required String baseUrl,
    required String apiKey,
    String? appUserId,
    FullRevenueHttpTransport? transport,
  }) async {
    final instance = await discover(baseUrl, transport: transport);
    await Purchases.setProxyURL(instance.sdkProxyUrl);
    final config = PurchasesConfiguration(apiKey)..appUserID = appUserId;
    await Purchases.configure(config);

    FullRevenueActiveConnection.set(
      baseUrl: instance.apiBaseUrl,
      apiKey: apiKey,
      transport: transport,
    );
    _activeInstance = instance;
    _activeClient = FullRevenueClient(
      baseUrl: instance.apiBaseUrl,
      apiKey: apiKey,
      transport: transport,
    );
    return instance;
  }
}
