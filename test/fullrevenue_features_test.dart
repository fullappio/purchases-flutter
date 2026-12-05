import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

class _RecordedRequest {
  final String method;
  final Uri uri;
  final Map<String, String>? headers;
  final String? body;

  const _RecordedRequest({
    required this.method,
    required this.uri,
    this.headers,
    this.body,
  });

  Map<String, dynamic> get jsonBody => body == null
      ? <String, dynamic>{}
      : jsonDecode(body!) as Map<String, dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('purchases_flutter');
  final channelLog = <MethodCall>[];

  setUp(() {
    FullRevenueConnect.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          channelLog.add(call);
          return null;
        });
  });

  tearDown(() {
    FullRevenueConnect.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    channelLog.clear();
  });

  group('Dynamic Multi-Instance Connection', () {
    test('discover parses /.well-known/fullrevenue.json manifest', () async {
      final requests = <_RecordedRequest>[];
      Future<FullRevenueHttpResponse> transport({
        required String method,
        required Uri uri,
        Map<String, String>? headers,
        String? body,
      }) async {
        requests.add(
          _RecordedRequest(
            method: method,
            uri: uri,
            headers: headers,
            body: body,
          ),
        );
        return FullRevenueHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'object': 'fullrevenue_instance',
            'name': 'FullRevenue',
            'version': '1.0',
            'edition': 'cloud',
            'api_base_url': 'https://up.fullapp.io',
            'sdk_proxy_url': 'https://up.fullapp.io',
            'signing_key_url':
                'https://up.fullapp.io/.well-known/fullrevenue-signing-key',
            'signing_key_public': 'ed25519_pub_key_abc',
            'oauth_metadata_url':
                'https://up.fullapp.io/.well-known/oauth-authorization-server',
            'connect_url': 'https://up.fullapp.io/v2/connect/projects',
            'features': {
              'paywalls': true,
              'onboardings': true,
              'deep_links': true,
              'experiments': true,
              'web_billing': false,
            },
          }),
        );
      }

      final instance = await FullRevenueConnect.discover(
        'https://up.fullapp.io///',
        transport: transport,
      );

      expect(requests, hasLength(1));
      expect(requests.first.method, 'GET');
      expect(
        requests.first.uri.toString(),
        'https://up.fullapp.io/.well-known/fullrevenue.json',
      );
      expect(instance.name, 'FullRevenue');
      expect(instance.version, '1.0');
      expect(instance.edition, 'cloud');
      expect(instance.apiBaseUrl, 'https://up.fullapp.io');
      expect(instance.sdkProxyUrl, 'https://up.fullapp.io');
      expect(instance.signingKeyPublic, 'ed25519_pub_key_abc');
      expect(
        instance.signingKeyUrl,
        'https://up.fullapp.io/.well-known/fullrevenue-signing-key',
      );
      expect(
        instance.oauthMetadataUrl,
        'https://up.fullapp.io/.well-known/oauth-authorization-server',
      );
      expect(instance.connectUrl, 'https://up.fullapp.io/v2/connect/projects');
      expect(instance.supportsPaywalls, isTrue);
      expect(instance.supportsOnboardings, isTrue);
      expect(instance.supportsDeepLinks, isTrue);
      expect(instance.features['web_billing'], isFalse);
    });

    test('discover throws FullRevenueHttpException on non-2xx', () async {
      Future<FullRevenueHttpResponse> transport({
        required String method,
        required Uri uri,
        Map<String, String>? headers,
        String? body,
      }) async => const FullRevenueHttpResponse(
        statusCode: 503,
        body: '{"message":"Instance unavailable"}',
      );

      await expectLater(
        () => FullRevenueConnect.discover(
          'https://up.example.com',
          transport: transport,
        ),
        throwsA(
          isA<FullRevenueHttpException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having((e) => e.message, 'message', 'Instance unavailable'),
        ),
      );
    });

    test(
      'configureDynamic discovers, configures Purchases, and switches instances',
      () async {
        Future<FullRevenueHttpResponse> multiTransport({
          required String method,
          required Uri uri,
          Map<String, String>? headers,
          String? body,
        }) async {
          final origin = '${uri.scheme}://${uri.host}';
          if (uri.path == '/.well-known/fullrevenue.json') {
            return FullRevenueHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'name': 'FullRevenue',
                'version': '1.0',
                'edition': 'oss',
                'api_base_url': origin,
                'sdk_proxy_url': origin,
                'features': {'onboardings': true, 'deep_links': true},
              }),
            );
          }
          return FullRevenueHttpResponse(
            statusCode: 200,
            body: jsonEncode({'onboarding': null}),
          );
        }

        final first = await FullRevenueConnect.configureDynamic(
          baseUrl: 'https://up.vocostar.com',
          apiKey: 'goog_voco_key',
          appUserId: 'user_voco',
          transport: multiTransport,
        );

        expect(first.sdkProxyUrl, 'https://up.vocostar.com');
        expect(FullRevenueConnect.activeBaseUrl, 'https://up.vocostar.com');
        expect(FullRevenueConnect.activeApiKey, 'goog_voco_key');
        expect(channelLog.map((c) => c.method).toList(), [
          'setProxyURLString',
          'setupPurchases',
        ]);
        expect(channelLog[0].arguments, {
          'proxyURLString': 'https://up.vocostar.com',
        });
        expect(channelLog[1].arguments['apiKey'], 'goog_voco_key');
        expect(channelLog[1].arguments['appUserId'], 'user_voco');

        channelLog.clear();

        final second = await FullRevenueConnect.configureDynamic(
          baseUrl: 'https://up.fullapp.io',
          apiKey: 'appl_fullapp_key',
          appUserId: 'user_fullapp',
          transport: multiTransport,
        );

        expect(second.sdkProxyUrl, 'https://up.fullapp.io');
        expect(FullRevenueConnect.activeBaseUrl, 'https://up.fullapp.io');
        expect(FullRevenueConnect.activeApiKey, 'appl_fullapp_key');
        expect(channelLog[0].arguments, {
          'proxyURLString': 'https://up.fullapp.io',
        });
        expect(channelLog[1].arguments['apiKey'], 'appl_fullapp_key');
      },
    );

    test('independent FullRevenueClient instances stay isolated', () async {
      final seenHosts = <String>[];
      final seenAuth = <String>[];

      Future<FullRevenueHttpResponse> transport({
        required String method,
        required Uri uri,
        Map<String, String>? headers,
        String? body,
      }) async {
        seenHosts.add(uri.host);
        seenAuth.add(headers?['Authorization'] ?? '');
        return FullRevenueHttpResponse(
          statusCode: 200,
          body: jsonEncode({'onboarding': null}),
        );
      }

      final clientA = FullRevenueClient(
        baseUrl: 'https://up.vocostar.com/',
        apiKey: 'key_a',
        transport: transport,
      );
      final clientB = FullRevenueClient(
        baseUrl: 'https://up.mabza.dev',
        apiKey: 'key_b',
        transport: transport,
      );

      await clientA.onboardings.fetch(appUserId: 'u1');
      await clientB.onboardings.fetch(appUserId: 'u2');

      expect(seenHosts, ['up.vocostar.com', 'up.mabza.dev']);
      expect(seenAuth, ['Bearer key_a', 'Bearer key_b']);
    });
  });

  group('Onboardings SDK & Engine', () {
    test(
      'OnboardingEngine evaluates all operators, priorities, and fallbacks',
      () {
        final doc = OnboardingDocument.fromJson({
          'version': 1,
          'default_locale': 'en_US',
          'screens': [
            {'id': 's_welcome', 'kind': 'welcome', 'blocks': []},
            {
              'id': 's_goal',
              'kind': 'quiz',
              'answer_key': 'goal',
              'blocks': [],
            },
            {'id': 's_sleep', 'kind': 'info', 'blocks': []},
            {'id': 's_focus', 'kind': 'info', 'blocks': []},
            {'id': 's_vip', 'kind': 'info', 'blocks': []},
            {'id': 's_general', 'kind': 'info', 'blocks': []},
            {'id': 's_end', 'kind': 'paywall_handoff', 'blocks': []},
          ],
          'transitions': [
            // Lower priority number wins even if listed later.
            {
              'from_screen_id': 's_goal',
              'to_screen_id': 's_general',
              'priority': 10,
              'condition': {'op': 'always'},
            },
            {
              'from_screen_id': 's_goal',
              'to_screen_id': 's_sleep',
              'priority': 1,
              'condition': {'op': 'eq', 'answer_key': 'goal', 'value': 'sleep'},
            },
            {
              'from_screen_id': 's_goal',
              'to_screen_id': 's_vip',
              'priority': 2,
              'condition': {'op': 'gt', 'answer_key': 'minutes', 'value': 30},
            },
            {
              'from_screen_id': 's_goal',
              'to_screen_id': 's_focus',
              'priority': 3,
              'condition': {
                'op': 'in',
                'answer_key': 'goal',
                'value': ['focus', 'deep_work'],
              },
            },
            // Invalid target screen must be ignored.
            {
              'from_screen_id': 's_sleep',
              'to_screen_id': 'does_not_exist',
              'priority': 0,
              'condition': {'op': 'always'},
            },
            {
              'from_screen_id': 's_sleep',
              'to_screen_id': 's_end',
              'priority': 1,
              'condition': {
                'op': 'contains',
                'answer_key': 'tags',
                'value': 'night',
              },
            },
            {
              'from_screen_id': 's_focus',
              'to_screen_id': 's_end',
              'priority': 1,
              'condition': {
                'op': 'contains',
                'answer_key': 'note',
                'value': 'pro',
              },
            },
            {
              'from_screen_id': 's_vip',
              'to_screen_id': 's_end',
              'priority': 1,
              'condition': {'op': 'lt', 'answer_key': 'age', 'value': 25},
            },
            {
              'from_screen_id': 's_vip',
              'to_screen_id': 's_general',
              'priority': 2,
              'condition': {'op': 'neq', 'answer_key': 'tier', 'value': 'free'},
            },
            {
              'from_screen_id': 's_general',
              'to_screen_id': 's_end',
              'priority': 0,
              'condition': {'op': 'exists', 'answer_key': 'email'},
            },
          ],
        });

        // Fallback sequential navigation when no transition exists.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_welcome', const {}),
          's_goal',
        );
        // Priority 1 eq wins over priority 10 always.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_goal', {'goal': 'sleep'}),
          's_sleep',
        );
        // gt numeric comparison.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_goal', {
            'goal': 'other',
            'minutes': 45,
          }),
          's_vip',
        );
        // in list comparison.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_goal', {
            'goal': 'deep_work',
            'minutes': 10,
          }),
          's_focus',
        );
        // Falls through to priority 10 always.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_goal', {'goal': 'other'}),
          's_general',
        );
        // contains on List + invalid transition target ignored.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_sleep', {
            'tags': ['morning', 'night'],
          }),
          's_end',
        );
        // contains on String.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_focus', {
            'note': 'want pro tools',
          }),
          's_end',
        );
        // lt & neq.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_vip', {'age': 20}),
          's_end',
        );
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_vip', {
            'age': 30,
            'tier': 'plus',
          }),
          's_general',
        );
        // exists ignores empty string.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_general', {'email': ''}),
          's_end', // falls back to next screen in screens[]
        );
        // Last screen returns null.
        expect(
          OnboardingEngine.evaluateNextScreen(doc, 's_end', const {}),
          isNull,
        );
      },
    );

    test(
      'OnboardingEngine resolves localization fallback chain and paywall variables',
      () {
        final doc = OnboardingDocument.fromJson({
          'version': 1,
          'default_locale': 'en_US',
          'resolved_locale': 'fr_FR',
          'resolved_strings': {'k_resolved': 'Depuis resolved_strings'},
          'localizations': {
            'en_US': {
              'k_resolved': 'Default resolved',
              'k_fr': 'Default fr',
              'k_en_only': 'English fallback',
            },
            'fr_FR': {'k_fr': 'Texte français', 'k_en_only': ''},
          },
          'screens': [
            {
              'id': 'q1',
              'kind': 'quiz',
              'answer_key': 'fitness_goal',
              'attribute_key': 'onboarding_goal',
              'blocks': [
                {
                  'type': 'slider',
                  'answer_key': 'minutes',
                  'attribute_key': 'daily_minutes',
                },
                {
                  'type': 'text_input',
                  'answer_key': 'bad',
                  'attribute_key': r'$reserved_skipped',
                },
              ],
            },
          ],
        });

        expect(
          OnboardingEngine.resolveText(doc, 'k_resolved'),
          'Depuis resolved_strings',
        );
        expect(OnboardingEngine.resolveText(doc, 'k_fr'), 'Texte français');
        expect(
          OnboardingEngine.resolveText(doc, 'k_en_only'),
          'English fallback',
        );
        expect(
          OnboardingEngine.resolveText(doc, 'k_missing', fallback: 'Default'),
          'Default',
        );

        final answers = <String, dynamic>{
          'fitness_goal': 'build_muscle',
          'minutes': 25,
          'tags': ['strength', 'mobility'],
          'accepted': true,
          'empty': null,
          'bad': 'ignored',
        };
        expect(OnboardingEngine.toPaywallVariables(answers), {
          'fitness_goal': 'build_muscle',
          'minutes': '25',
          'tags': 'strength,mobility',
          'accepted': 'true',
          'bad': 'ignored',
        });
        expect(OnboardingEngine.extractSubscriberAttributes(doc, answers), {
          'onboarding_goal': 'build_muscle',
          'daily_minutes': '25',
        });
      },
    );

    test('fetch and submitEvents match FullRevenue wire contract', () async {
      final requests = <_RecordedRequest>[];
      Future<FullRevenueHttpResponse> transport({
        required String method,
        required Uri uri,
        Map<String, String>? headers,
        String? body,
      }) async {
        requests.add(
          _RecordedRequest(
            method: method,
            uri: uri,
            headers: headers,
            body: body,
          ),
        );
        if (method == 'GET') {
          return FullRevenueHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'onboarding': {
                'id': 'onb_123',
                'identifier': 'fitness_quiz',
                'name': 'Fitness Quiz',
                'placement': 'app_launch',
                'revision': 3,
                'document': {
                  'version': 1,
                  'default_locale': 'en_US',
                  'resolved_locale': 'fr_FR',
                  'resolved_strings': {'welcome_title': 'Bienvenue'},
                  'theme': {'primary': '#F7B500'},
                  'screens': [
                    {
                      'id': 'welcome',
                      'kind': 'welcome',
                      'title_key': 'welcome_title',
                      'blocks': [
                        {'type': 'heading', 'text_key': 'welcome_title'},
                      ],
                    },
                  ],
                  'transitions': [],
                  'localizations': {
                    'en_US': {'welcome_title': 'Welcome'},
                    'fr_FR': {'welcome_title': 'Bienvenue'},
                  },
                  'exit_action': {
                    'kind': 'open_paywall',
                    'offering_id': 'pro_annual',
                  },
                },
              },
              'placement': 'app_launch',
            }),
          );
        }
        return FullRevenueHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'recorded': 2,
            'synced_attributes': {'fitness_goal': 'lose_weight'},
            'paywall_custom_variables': {'fitness_goal': 'lose_weight'},
          }),
        );
      }

      final client = FullRevenueOnboardings(
        baseUrl: 'https://up.fullapp.io',
        apiKey: 'goog_sdk_key',
        transport: transport,
      );

      final onboarding = await client.fetch(
        appUserId: 'user/with spaces',
        placement: 'app_launch',
        locale: 'fr_FR',
      );

      expect(onboarding, isNotNull);
      expect(onboarding!.id, 'onb_123');
      expect(onboarding.identifier, 'fitness_quiz');
      expect(onboarding.revision, 3);
      expect(onboarding.document.exitAction?.kind, 'open_paywall');
      expect(onboarding.document.exitAction?.offeringId, 'pro_annual');
      expect(
        requests[0].uri.toString(),
        'https://up.fullapp.io/v1/subscribers/user%2Fwith%20spaces/onboardings?placement=app_launch&locale=fr_FR',
      );
      expect(requests[0].headers?['Authorization'], 'Bearer goog_sdk_key');

      final eventsRes = await client.submitEvents(
        appUserId: 'user/with spaces',
        onboardingId: 'onb_123',
        events: [
          {'type': 'started', 'session_id': 'sess_1'},
          {'type': 'completed', 'session_id': 'sess_1'},
        ],
        answers: {'fitness_goal': 'lose_weight'},
        isSandbox: true,
      );

      expect(eventsRes.recorded, 2);
      expect(eventsRes.syncedAttributes, {'fitness_goal': 'lose_weight'});
      expect(eventsRes.paywallCustomVariables, {'fitness_goal': 'lose_weight'});
      expect(
        requests[1].uri.toString(),
        'https://up.fullapp.io/v1/subscribers/user%2Fwith%20spaces/onboardings/onb_123/events',
      );
      expect(requests[1].headers?['X-Is-Sandbox'], 'true');
      expect(requests[1].jsonBody['answers'], {'fitness_goal': 'lose_weight'});
    });
  });

  group('Deep Links & First-Party Attribution', () {
    test(
      'extractClickIdFromPlayReferrer parses Play Store referrer strings',
      () {
        expect(
          FullRevenueLinks.extractClickIdFromPlayReferrer(
            'fr_click_id=clk_abc123&utm_source=instagram&utm_campaign=launch',
          ),
          'clk_abc123',
        );
        expect(
          FullRevenueLinks.extractClickIdFromPlayReferrer(
            '?utm_source=ig&fr_click_id=clk_xyz%5F99',
          ),
          'clk_xyz_99',
        );
        expect(
          FullRevenueLinks.extractClickIdFromPlayReferrer('utm_source=google'),
          isNull,
        );
        expect(
          FullRevenueLinks.extractClickIdFromPlayReferrer('fr_click_id='),
          isNull,
        );
      },
    );

    test(
      'resolveLink handles direct, deferred, GDPR consent, and onLink stream',
      () async {
        final requests = <_RecordedRequest>[];
        var callIndex = 0;

        Future<FullRevenueHttpResponse> transport({
          required String method,
          required Uri uri,
          Map<String, String>? headers,
          String? body,
        }) async {
          requests.add(
            _RecordedRequest(
              method: method,
              uri: uri,
              headers: headers,
              body: body,
            ),
          );
          callIndex++;
          if (callIndex == 1) {
            return FullRevenueHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'matched': true,
                'match_type': 'direct',
                'is_deferred': false,
                'click_id': 'clk_direct',
                'deep_link': {
                  'id': 'lnk_1',
                  'slug': 'summer',
                  'short_url': 'https://up.fullapp.io/l/proj_1/summer',
                  'name': 'Summer Promo',
                  'route_path': '/promo/summer',
                  'payload': {'discount': 30},
                  'utm': {'source': 'instagram', 'campaign': 'summer'},
                  'og': {'title': 'Summer Sale'},
                  'fallbacks': {'web': 'https://example.com'},
                  'referrer_app_user_id': 'inviter_1',
                },
                'synced_attributes': {
                  r'$deepLinkId': 'lnk_1',
                  r'$mediaSource': 'instagram',
                },
              }),
            );
          }
          if (callIndex == 2) {
            return FullRevenueHttpResponse(
              statusCode: 200,
              body: jsonEncode({
                'matched': true,
                'match_type': 'play_referrer',
                'is_deferred': true,
                'click_id': 'clk_def',
                'deep_link': {
                  'id': 'lnk_2',
                  'slug': 'invite',
                  'short_url': 'https://up.fullapp.io/l/proj_1/invite',
                  'name': 'Invite',
                  'route_path': '/invite',
                  'payload': {'bonus_days': 7},
                  'utm': {},
                  'og': {},
                  'fallbacks': {},
                },
              }),
            );
          }
          return FullRevenueHttpResponse(
            statusCode: 200,
            body: jsonEncode({'matched': false, 'deep_link': null}),
          );
        }

        final links = FullRevenueLinks(
          baseUrl: 'https://up.fullapp.io',
          apiKey: 'goog_key',
          transport: transport,
        );

        final emitted = <DeepLinkResolution>[];
        final sub = links.onLink.listen(emitted.add);

        // 1. Direct Universal Link resolution (consent default true).
        expect(links.consentEnabled, isTrue);
        final direct = await links.resolveLink(
          url: 'https://up.fullapp.io/l/proj_1/summer?fr_click_id=clk_direct',
          appUserId: 'user_1',
        );
        expect(direct.matched, isTrue);
        expect(direct.matchType, 'direct');
        expect(direct.isDeferred, isFalse);
        expect(direct.deepLink?.routePath, '/promo/summer');
        expect(direct.deepLink?.payload, {'discount': 30});
        expect(direct.deepLink?.referrerAppUserId, 'inviter_1');
        expect(direct.syncedAttributes?[r'$deepLinkId'], 'lnk_1');
        expect(requests[0].jsonBody['consent_enabled'], isTrue);

        // 2. Deferred resolution with Play Install Referrer + device signals.
        final deferred = await links.resolveLink(
          playInstallReferrer: 'fr_click_id=clk_def&utm_source=ads',
          appUserId: 'user_2',
          isFirstLaunch: true,
          device: const DeviceLinkSignals(
            platform: 'android',
            osVersion: '15.1',
            language: 'fr-FR',
            timezone: 'Europe/Paris',
          ),
        );
        expect(deferred.matched, isTrue);
        expect(deferred.matchType, 'play_referrer');
        expect(deferred.isDeferred, isTrue);
        expect(requests[1].jsonBody['is_first_launch'], isTrue);
        expect(requests[1].jsonBody['device']['os_version'], '15.1');

        // 3. GDPR consent disabled -> unmatched does NOT emit on onLink.
        links.setConsentEnabled(false);
        expect(links.consentEnabled, isFalse);
        final unmatched = await links.resolveLink(isFirstLaunch: true);
        expect(unmatched.matched, isFalse);
        expect(unmatched.deepLink, isNull);
        expect(requests[2].jsonBody['consent_enabled'], isFalse);

        await Future<void>.delayed(Duration.zero);
        expect(emitted, hasLength(2));
        expect(emitted[0].deepLink?.slug, 'summer');
        expect(emitted[1].deepLink?.slug, 'invite');

        await sub.cancel();
        await links.dispose();
      },
    );

    test(
      'createLink posts to /v1/links/create and returns FullRevenueDeepLink',
      () async {
        final requests = <_RecordedRequest>[];
        Future<FullRevenueHttpResponse> transport({
          required String method,
          required Uri uri,
          Map<String, String>? headers,
          String? body,
        }) async {
          requests.add(
            _RecordedRequest(
              method: method,
              uri: uri,
              headers: headers,
              body: body,
            ),
          );
          return FullRevenueHttpResponse(
            statusCode: 201,
            body: jsonEncode({
              'object': 'deep_link',
              'id': 'lnk_created',
              'slug': 'alice-ref',
              'short_url': 'https://up.fullapp.io/l/proj_1/alice-ref',
              'name': 'Alice Referral',
              'route_path': '/referral/alice',
              'payload': {'credit': 10},
              'utm': {
                'source': 'referral',
                'medium': 'share',
                'campaign': 'friends',
              },
              'og': {
                'title': 'Join me',
                'description': 'Get 10 credits',
                'image_url': 'https://cdn.example.com/og.png',
              },
              'fallbacks': {
                'ios': 'https://apps.apple.com/app/id123',
                'android':
                    'https://play.google.com/store/apps/details?id=io.app',
                'web': 'https://example.com',
              },
              'referrer_app_user_id': 'alice_42',
            }),
          );
        }

        final links = FullRevenueLinks(
          baseUrl: 'https://up.fullapp.io',
          apiKey: 'appl_key',
          transport: transport,
        );

        final created = await links.createLink(
          slug: 'alice-ref',
          name: 'Alice Referral',
          routePath: '/referral/alice',
          payload: {'credit': 10},
          utmSource: 'referral',
          utmMedium: 'share',
          utmCampaign: 'friends',
          ogTitle: 'Join me',
          ogDescription: 'Get 10 credits',
          ogImageUrl: 'https://cdn.example.com/og.png',
          iosFallbackUrl: 'https://apps.apple.com/app/id123',
          androidFallbackUrl:
              'https://play.google.com/store/apps/details?id=io.app',
          webFallbackUrl: 'https://example.com',
          referrerAppUserId: 'alice_42',
        );

        expect(requests, hasLength(1));
        expect(requests.first.method, 'POST');
        expect(
          requests.first.uri.toString(),
          'https://up.fullapp.io/v1/links/create',
        );
        expect(requests.first.headers?['Authorization'], 'Bearer appl_key');
        expect(requests.first.jsonBody['route_path'], '/referral/alice');
        expect(requests.first.jsonBody['referrer_app_user_id'], 'alice_42');
        expect(created.id, 'lnk_created');
        expect(created.shortUrl, 'https://up.fullapp.io/l/proj_1/alice-ref');
        expect(created.utm['source'], 'referral');
        expect(created.og['title'], 'Join me');
        expect(created.fallbacks['ios'], 'https://apps.apple.com/app/id123');
        expect(created.referrerAppUserId, 'alice_42');

        await links.dispose();
      },
    );
  });
}
