import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Live end-to-end verification of the FullRevenue Flutter SDK against the deployed
/// Cloudflare Workers instances (`dev` and `main`).
///
/// Self-skips unless `FULLREVENUE_LIVE_TEST=1` is set in the environment so standard
/// offline `flutter test` runs stay fast and deterministic.
void main() {
  final runLive = Platform.environment['FULLREVENUE_LIVE_TEST'] == '1';

  const liveHosts = <String, String>{
    'dev (Mabza)': 'https://up.mabza.dev',
    'main (Vocostar)': 'https://up.vocostar.com',
    'main (FullApp)': 'https://up.fullapp.io',
  };

  group('FullRevenue live multi-instance verification (dev + main)', () {
    setUpAll(() {
      // flutter_test installs a mock HttpOverrides that blocks real sockets;
      // clearing it lets defaultFullRevenueHttpTransport reach Cloudflare over HTTPS.
      HttpOverrides.global = null;
    });

    for (final entry in liveHosts.entries) {
      test(
        'discovers instance and verifies onboarding/links endpoints on ${entry.key}',
        () async {
          final host = entry.value;

          // 1. Dynamic multi-instance discovery via /.well-known/fullrevenue.json
          final instance = await FullRevenueConnect.discover(host);
          expect(instance.name, 'FullRevenue');
          expect(instance.apiBaseUrl, host);
          expect(instance.sdkProxyUrl, host);
          expect(instance.signingKeyPublic, isNotEmpty);
          expect(instance.features['paywalls'], isTrue);
          expect(instance.features['onboardings'], isTrue);
          expect(instance.features['deep_links'], isTrue);
          expect(instance.features['oauth'], isTrue);

          // 2. Onboarding SDK route enforces API key auth cleanly (401 on unknown key)
          final client = FullRevenueClient(
            baseUrl: instance.apiBaseUrl,
            apiKey: 'appl_invalid_live_smoke_key',
          );
          await expectLater(
            () => client.onboardings.fetch(
              appUserId: 'live_smoke_user',
              placement: 'app_launch',
            ),
            throwsA(
              isA<FullRevenueHttpException>().having(
                (e) => e.statusCode,
                'statusCode',
                401,
              ),
            ),
          );

          // 3. Deep Links SDK route enforces API key auth cleanly (401 on unknown key)
          await expectLater(
            () => client.links.resolveLink(
              appUserId: 'live_smoke_user',
              isFirstLaunch: true,
            ),
            throwsA(
              isA<FullRevenueHttpException>().having(
                (e) => e.statusCode,
                'statusCode',
                401,
              ),
            ),
          );
        },
      );
    }
  }, skip: !runLive);
}
