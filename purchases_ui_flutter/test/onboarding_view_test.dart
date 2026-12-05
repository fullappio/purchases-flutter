import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';

FullRevenueOnboarding _buildFitnessOnboarding({int loaderMs = 300}) =>
    FullRevenueOnboarding.fromJson({
      'id': 'onb_fitness_1',
      'identifier': 'fitness_quiz',
      'name': 'Fitness Personalization Quiz',
      'placement': 'app_launch',
      'revision': 2,
      'document': {
        'version': 1,
        'default_locale': 'en_US',
        'resolved_locale': 'en_US',
        'theme': {
          'background': '#0A0A0A',
          'surface': '#161618',
          'primary': '#F7B500',
          'text': '#FFFFFF',
          'muted_text': '#A1A1AA',
          'corner_radius': 16,
        },
        'screens': [
          {
            'id': 'welcome',
            'kind': 'welcome',
            'title_key': 'welcome_title',
            'subtitle_key': 'welcome_sub',
            'cta_label_key': 'cta_start',
            'skip_allowed': false,
            'blocks': [
              {'type': 'heading', 'text_key': 'welcome_title'},
              {'type': 'text', 'text_key': 'welcome_sub'},
              {
                'type': 'feature_list',
                'items': ['feat_1', 'feat_2'],
              },
            ],
          },
          {
            'id': 'goal',
            'kind': 'quiz',
            'title_key': 'goal_title',
            'cta_label_key': 'cta_continue',
            'skip_allowed': false,
            'answer_key': 'fitness_goal',
            'attribute_key': 'fitness_goal',
            'blocks': [
              {
                'type': 'single_choice',
                'answer_key': 'fitness_goal',
                'options': [
                  {
                    'id': 'lose_weight',
                    'label_key': 'opt_lose_weight',
                    'emoji': '🔥',
                  },
                  {
                    'id': 'stay_active',
                    'label_key': 'opt_stay_active',
                    'emoji': '⚡',
                  },
                ],
              },
            ],
          },
          {
            'id': 'experience',
            'kind': 'quiz',
            'title_key': 'exp_title',
            'cta_label_key': 'cta_continue',
            'skip_allowed': true,
            'answer_key': 'experience_level',
            'blocks': [
              {
                'type': 'single_choice',
                'answer_key': 'experience_level',
                'options': [
                  {'id': 'beginner', 'label_key': 'opt_beginner'},
                  {'id': 'advanced', 'label_key': 'opt_advanced'},
                ],
              },
            ],
          },
          {
            'id': 'building_plan',
            'kind': 'loader',
            'title_key': 'loader_title',
            'auto_advance_ms': loaderMs,
            'skip_allowed': false,
            'blocks': [
              {'type': 'progress_loader', 'text_key': 'loader_title'},
            ],
          },
          {
            'id': 'paywall_ready',
            'kind': 'paywall_handoff',
            'title_key': 'ready_title',
            'cta_label_key': 'cta_unlock',
            'skip_allowed': true,
            'blocks': [
              {'type': 'heading', 'text_key': 'ready_title'},
            ],
          },
        ],
        'transitions': [
          {
            'from_screen_id': 'goal',
            'to_screen_id': 'building_plan',
            'priority': 1,
            'condition': {
              'op': 'eq',
              'answer_key': 'fitness_goal',
              'value': 'stay_active',
            },
          },
        ],
        'localizations': {
          'en_US': {
            'welcome_title': 'Your personalized training starts here',
            'welcome_sub': 'Answer 2 quick questions.',
            'feat_1': 'Adaptive weekly workouts',
            'feat_2': 'Smart recovery insights',
            'cta_start': 'Get Started',
            'cta_continue': 'Continue',
            'cta_unlock': 'See My Plan',
            'goal_title': 'What is your main goal?',
            'opt_lose_weight': 'Burn fat',
            'opt_stay_active': 'Stay active daily',
            'exp_title': 'How experienced are you?',
            'opt_beginner': 'Beginner',
            'opt_advanced': 'Advanced',
            'loader_title': 'Building your custom plan...',
            'ready_title': 'Your plan is ready',
          },
        },
        'exit_action': {'kind': 'open_paywall', 'offering_id': 'pro_default'},
      },
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const uiChannel = MethodChannel('purchases_ui_flutter');
  final uiLog = <MethodCall>[];

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(uiChannel, (call) async {
          uiLog.add(call);
          if (call.method == 'presentPaywall') {
            return 'PURCHASED';
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(uiChannel, null);
    uiLog.clear();
  });

  testWidgets(
    'multi-screen quiz progression with auto-advancing loader and callbacks',
    (tester) async {
      Map<String, dynamic>? completedAnswers;
      OnboardingExitAction? completedExit;
      String? paywallOfferingId;
      Map<String, CustomVariableValue>? paywallVars;

      await tester.pumpWidget(
        MaterialApp(
          home: FullRevenueOnboardingView(
            onboarding: _buildFitnessOnboarding(),
            onCompleted: (answers, exitAction) {
              completedAnswers = answers;
              completedExit = exitAction;
            },
            onOpenPaywall: (offeringId, customVars) {
              paywallOfferingId = offeringId;
              paywallVars = customVars;
            },
          ),
        ),
      );

      // Screen 1: welcome
      expect(
        find.text('Your personalized training starts here'),
        findsOneWidget,
      );
      expect(find.text('Adaptive weekly workouts'), findsOneWidget);
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      // Screen 2: goal
      expect(find.text('What is your main goal?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_option_lose_weight')),
      );
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Screen 3: experience (not skipped for lose_weight)
      expect(find.text('How experienced are you?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_option_beginner')),
      );
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pump();

      // Screen 4: progress_loader auto-advances after 300ms
      expect(find.text('Building your custom plan...'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('onboarding_loader_spinner')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      // Screen 5: paywall_ready
      expect(find.text('Your plan is ready'), findsOneWidget);
      await tester.tap(find.text('See My Plan'));
      await tester.pumpAndSettle();

      expect(completedAnswers, {
        'fitness_goal': 'lose_weight',
        'experience_level': 'beginner',
      });
      expect(completedExit?.kind, 'open_paywall');
      expect(paywallOfferingId, 'pro_default');
      expect(paywallVars, {
        'fitness_goal': const CustomVariableValue.string('lose_weight'),
        'experience_level': const CustomVariableValue.string('beginner'),
      });
    },
  );

  testWidgets(
    'conditional branching skips experience screen when stay_active selected',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FullRevenueOnboardingView(
            onboarding: _buildFitnessOnboarding(),
          ),
        ),
      );

      // Welcome -> Goal
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      // Pick stay_active -> transition jumps directly to building_plan!
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_option_stay_active')),
      );
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pump();

      expect(find.text('How experienced are you?'), findsNothing);
      expect(find.text('Building your custom plan...'), findsOneWidget);

      // Let timer complete cleanly before teardown.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Your plan is ready'), findsOneWidget);
    },
  );

  testWidgets('disposing mid-loader cancels auto-advance timer cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FullRevenueOnboardingView(
          onboarding: _buildFitnessOnboarding(loaderMs: 5000),
        ),
      ),
    );

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('onboarding_option_stay_active')),
    );
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Building your custom plan...'), findsOneWidget);

    // Unmount widget while 5s timer is active: no pending timer error should occur.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump();
  });

  testWidgets(
    'present() hands off to RevenueCatUI.presentPaywall with customVariables and tracks events',
    (tester) async {
      final submittedPayloads = <Map<String, dynamic>>[];
      final onboardingsClient = FullRevenueOnboardings(
        baseUrl: 'https://up.fullapp.io',
        apiKey: 'goog_test',
        transport:
            ({
              required String method,
              required Uri uri,
              Map<String, String>? headers,
              String? body,
            }) async {
              if (body != null) {
                submittedPayloads.add(jsonDecode(body) as Map<String, dynamic>);
              }
              return FullRevenueHttpResponse(
                statusCode: 200,
                body: jsonEncode({
                  'recorded': 4,
                  'synced_attributes': {'fitness_goal': 'stay_active'},
                  'paywall_custom_variables': {'fitness_goal': 'stay_active'},
                }),
              );
            },
      );

      OnboardingPresentationResult? presentationResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    presentationResult =
                        await FullRevenueOnboardingView.present(
                          context,
                          onboarding: _buildFitnessOnboarding(loaderMs: 150),
                          onboardingsClient: onboardingsClient,
                          appUserId: 'user_42',
                        );
                  },
                  child: const Text('Launch Onboarding'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Onboarding'));
      await tester.pumpAndSettle();

      // Welcome -> Goal -> stay_active -> Loader -> Paywall Handoff
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_option_stay_active')),
      );
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See My Plan'));
      await tester.pumpAndSettle();

      expect(presentationResult, isNotNull);
      expect(presentationResult!.completed, isTrue);
      expect(presentationResult!.paywallResult, PaywallResult.purchased);
      expect(presentationResult!.answers, {'fitness_goal': 'stay_active'});

      expect(uiLog, hasLength(1));
      expect(uiLog.first.method, 'presentPaywall');
      expect(uiLog.first.arguments['customVariables'], {
        'fitness_goal': 'stay_active',
      });
      expect(submittedPayloads, isNotEmpty);
      expect(submittedPayloads.first['answers'], {
        'fitness_goal': 'stay_active',
      });
    },
  );

  testWidgets(
    'renders multi_choice, text_input, slider, permission_prompt, testimonial, button, and skip',
    (tester) async {
      final requestedPermissions = <String>[];
      final customActions = <String>[];
      Map<String, dynamic>? dismissedAnswers;

      final richOnboarding = FullRevenueOnboarding.fromJson({
        'id': 'onb_rich',
        'identifier': 'rich_flow',
        'name': 'Rich Flow',
        'revision': 1,
        'document': {
          'version': 1,
          'default_locale': 'en_US',
          'screens': [
            {
              'id': 'inputs',
              'kind': 'input',
              'title_key': 'title',
              'cta_label_key': 'next',
              'skip_allowed': true,
              'blocks': [
                {
                  'type': 'multi_choice',
                  'answer_key': 'topics',
                  'options': [
                    {'id': 'sleep', 'label': 'Sleep'},
                    {'id': 'focus', 'label': 'Focus'},
                  ],
                },
                {
                  'type': 'text_input',
                  'answer_key': 'nickname',
                  'placeholder': 'Your name',
                },
                {
                  'type': 'slider',
                  'answer_key': 'daily_minutes',
                  'min': 5,
                  'max': 30,
                  'step': 5,
                  'default': 15,
                },
                {'type': 'spacer', 'height': 12},
                {
                  'type': 'permission_prompt',
                  'permission': 'notifications',
                  'text': 'Enable daily reminders',
                },
                {
                  'type': 'testimonial',
                  'text': 'Best app ever!',
                  'author': 'Alex',
                },
                {
                  'type': 'button',
                  'label': 'Learn More',
                  'action_id': 'open_faq',
                },
              ],
            },
          ],
          'localizations': {
            'en_US': {'title': 'Personalize', 'next': 'Done'},
          },
          'exit_action': {'kind': 'close'},
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          home: FullRevenueOnboardingView(
            onboarding: richOnboarding,
            onPermissionRequested: requestedPermissions.add,
            onCustomAction: (actionId, _) => customActions.add(actionId),
            onDismissed: (answers) => dismissedAnswers = answers,
          ),
        ),
      );

      expect(find.text('Personalize'), findsOneWidget);
      expect(find.text('Best app ever!'), findsOneWidget);
      expect(find.text('— Alex'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_option_sleep')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_option_focus')),
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('onboarding_input_nickname')),
        'Maya',
      );
      await tester.ensureVisible(
        find.byKey(
          const ValueKey<String>('onboarding_permission_notifications'),
        ),
      );
      await tester.tap(
        find.byKey(
          const ValueKey<String>('onboarding_permission_notifications'),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('onboarding_block_button_open_faq')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_block_button_open_faq')),
      );
      await tester.pump();

      expect(requestedPermissions, ['notifications']);
      expect(customActions, ['open_faq']);

      // Tapping Skip on the last screen dismisses with collected answers.
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_skip_button')),
      );
      await tester.pump();

      expect(dismissedAnswers?['nickname'], 'Maya');
      expect(dismissedAnswers?['daily_minutes'], 15.0);
      expect(dismissedAnswers?['topics'], containsAll(['sleep', 'focus']));
    },
  );
}
