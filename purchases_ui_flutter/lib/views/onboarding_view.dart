import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:purchases_flutter/fullrevenue/fullrevenue_onboardings.dart';
import 'package:purchases_flutter/models/offering_wrapper.dart';

import '../purchases_ui_flutter.dart';

/// Converts collected onboarding [answers] into typed [CustomVariableValue]
/// entries ready for `RevenueCatUI.presentPaywall(customVariables: ...)`.
Map<String, CustomVariableValue> onboardingAnswersToCustomVariables(
  Map<String, dynamic> answers,
) {
  final out = <String, CustomVariableValue>{};
  answers.forEach((key, value) {
    if (value == null) {
      return;
    }
    if (value is bool) {
      out[key] = CustomVariableValue.boolean(value);
    } else if (value is num) {
      out[key] = CustomVariableValue.number(value.toDouble());
    } else if (value is String) {
      out[key] = CustomVariableValue.string(value);
    } else if (value is List) {
      final joined = value
          .where((item) => item != null)
          .map((item) => item.toString())
          .join(',');
      if (joined.isNotEmpty) {
        out[key] = CustomVariableValue.string(joined);
      }
    } else if (value is Map) {
      out[key] = CustomVariableValue.string(jsonEncode(value));
    } else {
      out[key] = CustomVariableValue.string(value.toString());
    }
  });
  return out;
}

/// Outcome returned by [FullRevenueOnboardingView.present] and
/// `FullRevenueOnboarding.present`.
class OnboardingPresentationResult {
  final bool completed;
  final bool dismissed;
  final Map<String, dynamic> answers;
  final OnboardingExitAction? exitAction;
  final PaywallResult? paywallResult;

  const OnboardingPresentationResult({
    required this.completed,
    required this.dismissed,
    required this.answers,
    this.exitAction,
    this.paywallResult,
  });

  OnboardingPresentationResult copyWith({
    bool? completed,
    bool? dismissed,
    Map<String, dynamic>? answers,
    OnboardingExitAction? exitAction,
    PaywallResult? paywallResult,
  }) => OnboardingPresentationResult(
    completed: completed ?? this.completed,
    dismissed: dismissed ?? this.dismissed,
    answers: answers ?? this.answers,
    exitAction: exitAction ?? this.exitAction,
    paywallResult: paywallResult ?? this.paywallResult,
  );
}

/// Native Flutter renderer for FullRevenue Adapty-style onboarding flows.
class FullRevenueOnboardingView extends StatefulWidget {
  final FullRevenueOnboarding onboarding;
  final FullRevenueOnboardings? onboardingsClient;
  final String? appUserId;
  final bool isSandbox;
  final void Function(
    Map<String, dynamic> answers,
    OnboardingExitAction? exitAction,
  )?
  onCompleted;
  final void Function(Map<String, dynamic> answers)? onDismissed;
  final void Function(
    String? offeringId,
    Map<String, CustomVariableValue> customVariables,
  )?
  onOpenPaywall;
  final void Function(String actionId, Map<String, dynamic> answers)?
  onCustomAction;
  final void Function(String permission)? onPermissionRequested;

  const FullRevenueOnboardingView({
    super.key,
    required this.onboarding,
    this.onboardingsClient,
    this.appUserId,
    this.isSandbox = false,
    this.onCompleted,
    this.onDismissed,
    this.onOpenPaywall,
    this.onCustomAction,
    this.onPermissionRequested,
  });

  /// Presents [onboarding] in a fullscreen modal route.
  ///
  /// When [autoPresentPaywall] is `true` and the onboarding finishes with an
  /// `open_paywall` exit action, this helper hands off directly to
  /// `RevenueCatUI.presentPaywall(customVariables: ...)` using the answers
  /// collected during the flow.
  static Future<OnboardingPresentationResult?> present(
    BuildContext context, {
    required FullRevenueOnboarding onboarding,
    FullRevenueOnboardings? onboardingsClient,
    String? appUserId,
    bool isSandbox = false,
    bool autoPresentPaywall = true,
    Offering? offering,
    Future<Offering?> Function(String offeringId)? resolveOffering,
    void Function(
      Map<String, dynamic> answers,
      OnboardingExitAction? exitAction,
    )?
    onCompleted,
    void Function(Map<String, dynamic> answers)? onDismissed,
    void Function(
      String? offeringId,
      Map<String, CustomVariableValue> customVariables,
    )?
    onOpenPaywall,
    void Function(String actionId, Map<String, dynamic> answers)?
    onCustomAction,
    void Function(String permission)? onPermissionRequested,
  }) async {
    final result = await Navigator.of(context)
        .push<OnboardingPresentationResult>(
          MaterialPageRoute<OnboardingPresentationResult>(
            fullscreenDialog: true,
            builder: (routeContext) => FullRevenueOnboardingView(
              onboarding: onboarding,
              onboardingsClient: onboardingsClient,
              appUserId: appUserId,
              isSandbox: isSandbox,
              onCompleted: (answers, exitAction) {
                onCompleted?.call(answers, exitAction);
                if (Navigator.of(routeContext).canPop()) {
                  Navigator.of(routeContext).pop(
                    OnboardingPresentationResult(
                      completed: true,
                      dismissed: false,
                      answers: answers,
                      exitAction: exitAction,
                    ),
                  );
                }
              },
              onDismissed: (answers) {
                onDismissed?.call(answers);
                if (Navigator.of(routeContext).canPop()) {
                  Navigator.of(routeContext).pop(
                    OnboardingPresentationResult(
                      completed: false,
                      dismissed: true,
                      answers: answers,
                    ),
                  );
                }
              },
              onOpenPaywall: onOpenPaywall,
              onCustomAction: onCustomAction,
              onPermissionRequested: onPermissionRequested,
            ),
          ),
        );

    if (result != null &&
        result.completed &&
        autoPresentPaywall &&
        result.exitAction?.kind == 'open_paywall') {
      final customVariables = onboardingAnswersToCustomVariables(
        result.answers,
      );
      var targetOffering = offering;
      final offeringId = result.exitAction?.offeringId;
      if (targetOffering == null &&
          offeringId != null &&
          offeringId.isNotEmpty &&
          resolveOffering != null) {
        targetOffering = await resolveOffering(offeringId);
      }

      final paywallResult = await RevenueCatUI.presentPaywall(
        offering: targetOffering,
        customVariables: customVariables,
      );

      if (onboardingsClient != null &&
          appUserId != null &&
          appUserId.isNotEmpty) {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final handoffEvents = <Map<String, dynamic>>[
          {
            'type': 'paywall_opened',
            'timestamp_ms': nowMs,
            'payload': {if (offeringId != null) 'offering_id': offeringId},
          },
          if (paywallResult == PaywallResult.purchased)
            {
              'type': 'converted',
              'timestamp_ms': nowMs,
              'payload': {'result': paywallResult.name},
            },
        ];
        unawaited(
          onboardingsClient
              .submitEvents(
                appUserId: appUserId,
                onboardingId: onboarding.id,
                events: handoffEvents,
                answers: result.answers,
                isSandbox: isSandbox,
              )
              .then<void>((_) {}, onError: (_) {}),
        );
      }

      return result.copyWith(paywallResult: paywallResult);
    }

    return result;
  }

  @override
  State<FullRevenueOnboardingView> createState() =>
      _FullRevenueOnboardingViewState();
}

/// Convenience extension allowing `onboarding.present(context, ...)` directly
/// on any [FullRevenueOnboarding] instance without colliding with the model
/// class name exported by `purchases_flutter`.
extension FullRevenueOnboardingPresentation on FullRevenueOnboarding {
  /// Presents this onboarding fullscreen using [FullRevenueOnboardingView.present].
  Future<OnboardingPresentationResult?> present(
    BuildContext context, {
    FullRevenueOnboardings? onboardingsClient,
    String? appUserId,
    bool isSandbox = false,
    bool autoPresentPaywall = true,
    Offering? offering,
    Future<Offering?> Function(String offeringId)? resolveOffering,
    void Function(
      Map<String, dynamic> answers,
      OnboardingExitAction? exitAction,
    )?
    onCompleted,
    void Function(Map<String, dynamic> answers)? onDismissed,
    void Function(
      String? offeringId,
      Map<String, CustomVariableValue> customVariables,
    )?
    onOpenPaywall,
    void Function(String actionId, Map<String, dynamic> answers)?
    onCustomAction,
    void Function(String permission)? onPermissionRequested,
  }) => FullRevenueOnboardingView.present(
    context,
    onboarding: this,
    onboardingsClient: onboardingsClient,
    appUserId: appUserId,
    isSandbox: isSandbox,
    autoPresentPaywall: autoPresentPaywall,
    offering: offering,
    resolveOffering: resolveOffering,
    onCompleted: onCompleted,
    onDismissed: onDismissed,
    onOpenPaywall: onOpenPaywall,
    onCustomAction: onCustomAction,
    onPermissionRequested: onPermissionRequested,
  );
}

class _FullRevenueOnboardingViewState extends State<FullRevenueOnboardingView> {
  final Map<String, dynamic> _answers = <String, dynamic>{};
  final List<String> _history = <String>[];
  final List<Map<String, dynamic>> _events = <Map<String, dynamic>>[];
  final Map<String, TextEditingController> _textControllers =
      <String, TextEditingController>{};

  late final String _sessionId;
  String? _currentScreenId;
  Timer? _autoAdvanceTimer;
  bool _finished = false;

  OnboardingDocument get _doc => widget.onboarding.document;

  OnboardingScreen? get _currentScreen {
    final id = _currentScreenId;
    if (id == null) {
      return null;
    }
    for (final screen in _doc.screens) {
      if (screen.id == id) {
        return screen;
      }
    }
    return null;
  }

  int get _currentScreenIndex {
    final id = _currentScreenId;
    if (id == null) {
      return 0;
    }
    final idx = _doc.screens.indexWhere((s) => s.id == id);
    return idx >= 0 ? idx : 0;
  }

  @override
  void initState() {
    super.initState();
    _sessionId =
        'onbs_${DateTime.now().millisecondsSinceEpoch}_${widget.onboarding.id}';
    if (_doc.screens.isNotEmpty) {
      _recordEvent('started');
      _enterScreen(_doc.screens.first, recordHistory: false);
    }
  }

  @override
  void dispose() {
    _cancelAutoAdvanceTimer();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _cancelAutoAdvanceTimer() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = null;
  }

  void _enterScreen(OnboardingScreen screen, {required bool recordHistory}) {
    _cancelAutoAdvanceTimer();
    if (recordHistory && _currentScreenId != null) {
      _history.add(_currentScreenId!);
    }
    _currentScreenId = screen.id;
    _initializeScreenDefaults(screen);
    _recordEvent('screen_viewed', screenId: screen.id);

    final delayMs = _autoAdvanceDelayMs(screen);
    if (delayMs != null && delayMs > 0) {
      _autoAdvanceTimer = Timer(Duration(milliseconds: delayMs), () {
        if (!mounted || _finished || _currentScreenId != screen.id) {
          return;
        }
        _handlePrimaryAdvance();
      });
    }
  }

  int? _autoAdvanceDelayMs(OnboardingScreen screen) {
    if (screen.autoAdvanceMs != null) {
      return screen.autoAdvanceMs;
    }
    for (final block in screen.blocks) {
      if (block.type == 'progress_loader') {
        return block.autoAdvanceMs ?? 2000;
      }
    }
    if (screen.kind == 'loader') {
      return 2000;
    }
    return null;
  }

  void _initializeScreenDefaults(OnboardingScreen screen) {
    for (final block in screen.blocks) {
      if (block.type == 'slider') {
        final key = _answerKeyFor(screen, block);
        if (key != null && !_answers.containsKey(key)) {
          final fallback = (block.defaultValue is num)
              ? (block.defaultValue as num).toDouble()
              : (block.min?.toDouble() ?? 0.0);
          _answers[key] = fallback;
        }
      }
    }
  }

  String? _answerKeyFor(OnboardingScreen screen, OnboardingBlock block) {
    final key = block.answerKey ?? screen.answerKey;
    return (key != null && key.isNotEmpty) ? key : null;
  }

  void _recordEvent(
    String type, {
    String? screenId,
    Map<String, dynamic>? payload,
  }) {
    _events.add({
      'type': type,
      'session_id': _sessionId,
      if (screenId != null) 'screen_id': screenId,
      if (payload != null) 'payload': payload,
      'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
    });
  }

  void _flushEvents() {
    final client = widget.onboardingsClient;
    final userId = widget.appUserId;
    if (client == null || userId == null || userId.isEmpty) {
      return;
    }
    final eventsCopy = List<Map<String, dynamic>>.from(_events);
    final answersCopy = Map<String, dynamic>.from(_answers);
    unawaited(
      client
          .submitEvents(
            appUserId: userId,
            onboardingId: widget.onboarding.id,
            events: eventsCopy,
            answers: answersCopy,
            isSandbox: widget.isSandbox,
          )
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  void _setAnswer(String key, dynamic value, {String? screenId}) {
    setState(() {
      _answers[key] = value;
    });
    _recordEvent(
      'answer_submitted',
      screenId: screenId ?? _currentScreenId,
      payload: {'answer_key': key, 'value': value},
    );
  }

  void _handlePrimaryAdvance() {
    final screen = _currentScreen;
    if (screen == null || _finished) {
      return;
    }

    for (final block in screen.blocks) {
      if (block.type == 'permission_prompt') {
        widget.onPermissionRequested?.call(block.permission ?? 'notifications');
      }
    }

    _advanceFrom(screen);
  }

  void _handleSkip() {
    final screen = _currentScreen;
    if (screen == null || _finished) {
      return;
    }
    final nextId = OnboardingEngine.evaluateNextScreen(
      _doc,
      screen.id,
      _answers,
    );
    if (nextId == null) {
      _handleDismiss();
      return;
    }
    _recordEvent('screen_skipped', screenId: screen.id);
    final nextScreen = _findScreenById(nextId);
    if (nextScreen != null) {
      setState(() {
        _enterScreen(nextScreen, recordHistory: true);
      });
    } else {
      _handleDismiss();
    }
  }

  void _handleBack() {
    if (_history.isEmpty || _finished) {
      return;
    }
    final previousId = _history.removeLast();
    final previous = _findScreenById(previousId);
    if (previous != null) {
      setState(() {
        _enterScreen(previous, recordHistory: false);
      });
    }
  }

  void _advanceFrom(OnboardingScreen screen) {
    final nextId = OnboardingEngine.evaluateNextScreen(
      _doc,
      screen.id,
      _answers,
    );
    if (nextId != null) {
      final nextScreen = _findScreenById(nextId);
      if (nextScreen != null) {
        setState(() {
          _enterScreen(nextScreen, recordHistory: true);
        });
        return;
      }
    }
    _completeOnboarding();
  }

  void _completeOnboarding() {
    if (_finished) {
      return;
    }
    _finished = true;
    _cancelAutoAdvanceTimer();
    _recordEvent('completed', screenId: _currentScreenId);
    _flushEvents();

    final snapshot = Map<String, dynamic>.unmodifiable(_answers);
    final exitAction = _doc.exitAction;
    if (exitAction?.kind == 'open_paywall') {
      final customVariables = onboardingAnswersToCustomVariables(_answers);
      widget.onOpenPaywall?.call(exitAction?.offeringId, customVariables);
    } else if (exitAction?.kind == 'custom') {
      widget.onCustomAction?.call(exitAction?.actionId ?? 'custom', snapshot);
    }
    widget.onCompleted?.call(snapshot, exitAction);
  }

  void _handleDismiss() {
    if (_finished) {
      return;
    }
    _finished = true;
    _cancelAutoAdvanceTimer();
    _recordEvent('dismissed', screenId: _currentScreenId);
    _flushEvents();
    widget.onDismissed?.call(Map<String, dynamic>.unmodifiable(_answers));
  }

  OnboardingScreen? _findScreenById(String id) {
    for (final screen in _doc.screens) {
      if (screen.id == id) {
        return screen;
      }
    }
    return null;
  }

  Color get _bgColor =>
      _parseHexColor(_doc.theme['background'], const Color(0xFF0A0A0A));

  Color get _surfaceColor =>
      _parseHexColor(_doc.theme['surface'], const Color(0xFF161618));

  Color get _primaryColor =>
      _parseHexColor(_doc.theme['primary'], const Color(0xFFF7B500));

  Color get _textColor =>
      _parseHexColor(_doc.theme['text'], const Color(0xFFFFFFFF));

  Color get _mutedTextColor =>
      _parseHexColor(_doc.theme['muted_text'], const Color(0xFFA1A1AA));

  double get _cornerRadius =>
      (_doc.theme['corner_radius'] as num?)?.toDouble() ?? 14.0;

  Color get _onPrimaryColor =>
      _primaryColor.computeLuminance() > 0.5 ? Colors.black : Colors.white;

  String _resolve(String? key, {String fallback = ''}) =>
      OnboardingEngine.resolveText(_doc, key, fallback: fallback);

  @override
  Widget build(BuildContext context) {
    final screen = _currentScreen;
    if (screen == null) {
      return Scaffold(
        backgroundColor: _bgColor,
        body: Center(
          child: Text(
            'No onboarding screens available.',
            style: TextStyle(color: _textColor),
          ),
        ),
      );
    }

    final totalScreens = _doc.screens.length;
    final progress = totalScreens > 0
        ? (_currentScreenIndex + 1) / totalScreens
        : 1.0;

    final hasHeadingForTitle =
        screen.titleKey != null &&
        screen.blocks.any(
          (b) =>
              (b.type == 'heading' || b.type == 'progress_loader') &&
              b.textKey == screen.titleKey,
        );
    final hasTextForSubtitle =
        screen.subtitleKey != null &&
        screen.blocks.any(
          (b) =>
              (b.type == 'text' || b.type == 'permission_prompt') &&
              b.textKey == screen.subtitleKey,
        );
    final isAutoLoader = screen.kind == 'loader' && screen.ctaLabelKey == null;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  if (_history.isNotEmpty && !isAutoLoader)
                    IconButton(
                      key: const ValueKey<String>('onboarding_back_button'),
                      onPressed: _handleBack,
                      icon: Icon(Icons.arrow_back, color: _textColor),
                    )
                  else
                    const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        key: const ValueKey<String>('onboarding_progress'),
                        value: progress.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: _surfaceColor,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _primaryColor,
                        ),
                      ),
                    ),
                  ),
                  if (screen.skipAllowed)
                    TextButton(
                      key: const ValueKey<String>('onboarding_skip_button'),
                      onPressed: _handleSkip,
                      child: Text(
                        'Skip',
                        style: TextStyle(color: _mutedTextColor),
                      ),
                    )
                  else
                    const SizedBox(width: 8),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (screen.titleKey != null && !hasHeadingForTitle) ...[
                      Text(
                        _resolve(screen.titleKey),
                        style: TextStyle(
                          color: _textColor,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (screen.subtitleKey != null && !hasTextForSubtitle) ...[
                      Text(
                        _resolve(screen.subtitleKey),
                        style: TextStyle(
                          color: _mutedTextColor,
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    for (var i = 0; i < screen.blocks.length; i++) ...[
                      _buildBlock(screen, screen.blocks[i], i),
                      if (i < screen.blocks.length - 1)
                        const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            ),
            if (!isAutoLoader)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    key: const ValueKey<String>('onboarding_cta_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: _onPrimaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(_cornerRadius),
                      ),
                    ),
                    onPressed: _handlePrimaryAdvance,
                    child: Text(
                      _resolve(screen.ctaLabelKey, fallback: 'Continue'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlock(
    OnboardingScreen screen,
    OnboardingBlock block,
    int index,
  ) {
    switch (block.type) {
      case 'heading':
        return Text(
          _resolve(block.textKey, fallback: block.text ?? ''),
          style: TextStyle(
            color: _textColor,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        );
      case 'text':
        return Text(
          _resolve(block.textKey, fallback: block.text ?? ''),
          style: TextStyle(color: _mutedTextColor, fontSize: 16, height: 1.45),
        );
      case 'image':
        final url = block.imageUrl ?? '';
        return ClipRRect(
          borderRadius: BorderRadius.circular(_cornerRadius),
          child: url.isNotEmpty
              ? Image.network(
                  url,
                  height: block.height ?? 200,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: block.height ?? 200,
                    color: _surfaceColor,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.image_outlined,
                      color: _mutedTextColor,
                      size: 40,
                    ),
                  ),
                )
              : Container(
                  height: block.height ?? 200,
                  color: _surfaceColor,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.image_outlined,
                    color: _mutedTextColor,
                    size: 40,
                  ),
                ),
        );
      case 'single_choice':
        return _buildSingleChoice(screen, block);
      case 'multi_choice':
        return _buildMultiChoice(screen, block);
      case 'text_input':
        return _buildTextInput(screen, block, index);
      case 'slider':
        return _buildSlider(screen, block);
      case 'feature_list':
        return _buildFeatureList(block);
      case 'progress_loader':
        return _buildProgressLoader(block);
      case 'permission_prompt':
        return _buildPermissionPrompt(block);
      case 'testimonial':
        return _buildTestimonial(block);
      case 'spacer':
        return SizedBox(height: block.height ?? 16);
      case 'button':
        return _buildActionButton(block);
      default:
        final fallbackText = _resolve(
          block.textKey ?? block.labelKey,
          fallback: block.text ?? '',
        );
        if (fallbackText.isEmpty) {
          return const SizedBox.shrink();
        }
        return Text(
          fallbackText,
          style: TextStyle(color: _textColor, fontSize: 15),
        );
    }
  }

  Widget _buildSingleChoice(OnboardingScreen screen, OnboardingBlock block) {
    final answerKey = _answerKeyFor(screen, block) ?? screen.id;
    final selected = _answers[answerKey]?.toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < block.options.length; i++) ...[
          _buildOptionCard(
            option: block.options[i],
            selected: selected == block.options[i].id,
            multi: false,
            onTap: () =>
                _setAnswer(answerKey, block.options[i].id, screenId: screen.id),
          ),
          if (i < block.options.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildMultiChoice(OnboardingScreen screen, OnboardingBlock block) {
    final answerKey = _answerKeyFor(screen, block) ?? screen.id;
    final current = _answers[answerKey];
    final selectedSet = current is List
        ? current.map((e) => e.toString()).toSet()
        : <String>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < block.options.length; i++) ...[
          _buildOptionCard(
            option: block.options[i],
            selected: selectedSet.contains(block.options[i].id),
            multi: true,
            onTap: () {
              final liveCurrent = _answers[answerKey];
              final next = liveCurrent is List
                  ? liveCurrent.map((e) => e.toString()).toSet()
                  : <String>{};
              if (next.contains(block.options[i].id)) {
                next.remove(block.options[i].id);
              } else {
                next.add(block.options[i].id);
              }
              _setAnswer(answerKey, next.toList(), screenId: screen.id);
            },
          ),
          if (i < block.options.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildOptionCard({
    required OnboardingChoiceOption option,
    required bool selected,
    required bool multi,
    required VoidCallback onTap,
  }) {
    final label = _resolve(
      option.labelKey,
      fallback: option.label ?? option.id,
    );
    final description =
        option.descriptionKey != null || option.description != null
        ? _resolve(option.descriptionKey, fallback: option.description ?? '')
        : '';

    return InkWell(
      key: ValueKey<String>('onboarding_option_${option.id}'),
      borderRadius: BorderRadius.circular(_cornerRadius),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(_cornerRadius),
          border: Border.all(
            color: selected ? _primaryColor : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            if (option.emoji != null && option.emoji!.isNotEmpty) ...[
              Text(option.emoji!, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(color: _mutedTextColor, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              multi
                  ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
                  : (selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked),
              color: selected ? _primaryColor : _mutedTextColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextInput(
    OnboardingScreen screen,
    OnboardingBlock block,
    int index,
  ) {
    final answerKey = _answerKeyFor(screen, block) ?? '${screen.id}_$index';
    final controller = _textControllers.putIfAbsent(
      answerKey,
      () => TextEditingController(text: _answers[answerKey]?.toString() ?? ''),
    );
    final label = block.labelKey != null || block.label != null
        ? _resolve(block.labelKey, fallback: block.label ?? '')
        : null;
    final placeholder = _resolve(
      block.placeholderKey,
      fallback: block.placeholder ?? '',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null && label.isNotEmpty) ...[
          Text(
            label,
            style: TextStyle(
              color: _textColor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextField(
          key: ValueKey<String>('onboarding_input_$answerKey'),
          controller: controller,
          style: TextStyle(color: _textColor),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: TextStyle(color: _mutedTextColor),
            filled: true,
            fillColor: _surfaceColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(_cornerRadius),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(_cornerRadius),
              borderSide: BorderSide(color: _primaryColor, width: 2),
            ),
          ),
          onChanged: (value) =>
              _setAnswer(answerKey, value, screenId: screen.id),
        ),
      ],
    );
  }

  Widget _buildSlider(OnboardingScreen screen, OnboardingBlock block) {
    final answerKey = _answerKeyFor(screen, block) ?? screen.id;
    final minVal = block.min?.toDouble() ?? 0.0;
    final maxVal = block.max?.toDouble() ?? 100.0;
    final stepVal = block.step?.toDouble();
    final rawCurrent = _answers[answerKey];
    final current =
        (rawCurrent is num
                ? rawCurrent.toDouble()
                : (block.defaultValue is num
                      ? (block.defaultValue as num).toDouble()
                      : minVal))
            .clamp(minVal, maxVal);
    final divisions = (stepVal != null && stepVal > 0 && maxVal > minVal)
        ? ((maxVal - minVal) / stepVal).round()
        : null;
    final displayValue = current % 1 == 0
        ? current.toInt().toString()
        : current.toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(_cornerRadius),
      ),
      child: Column(
        children: [
          Text(
            displayValue,
            style: TextStyle(
              color: _primaryColor,
              fontSize: 32,
              fontWeight: FontWeight.w700,
            ),
          ),
          Slider(
            key: ValueKey<String>('onboarding_slider_$answerKey'),
            value: current,
            min: minVal,
            max: maxVal,
            divisions: divisions,
            activeColor: _primaryColor,
            inactiveColor: _mutedTextColor.withValues(alpha: 0.3),
            onChanged: (value) => _setAnswer(
              answerKey,
              value % 1 == 0 ? value.toInt() : value,
              screenId: screen.id,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureList(OnboardingBlock block) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in block.items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.check_circle, color: _primaryColor, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _resolve(item, fallback: item),
                  style: TextStyle(color: _textColor, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _buildProgressLoader(OnboardingBlock block) {
    final label = _resolve(block.textKey, fallback: block.text ?? '');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
              key: const ValueKey<String>('onboarding_loader_spinner'),
              strokeWidth: 4,
              valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
            ),
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textColor,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPermissionPrompt(OnboardingBlock block) {
    final permission = block.permission ?? 'notifications';
    final description = _resolve(block.textKey, fallback: block.text ?? '');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(_cornerRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                permission == 'notifications'
                    ? Icons.notifications_active_outlined
                    : Icons.shield_outlined,
                color: _primaryColor,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  description.isNotEmpty
                      ? description
                      : 'Allow $permission access',
                  style: TextStyle(color: _textColor, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: ValueKey<String>('onboarding_permission_$permission'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _primaryColor,
              side: BorderSide(color: _primaryColor),
            ),
            onPressed: () => widget.onPermissionRequested?.call(permission),
            child: Text('Allow $permission'),
          ),
        ],
      ),
    );
  }

  Widget _buildTestimonial(OnboardingBlock block) {
    final quote = _resolve(block.textKey, fallback: block.text ?? '');
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(_cornerRadius),
        border: Border(left: BorderSide(color: _primaryColor, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            quote,
            style: TextStyle(
              color: _textColor,
              fontSize: 16,
              fontStyle: FontStyle.italic,
              height: 1.45,
            ),
          ),
          if (block.author != null && block.author!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '— ${block.author}',
              style: TextStyle(
                color: _mutedTextColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButton(OnboardingBlock block) {
    final label = _resolve(
      block.labelKey ?? block.textKey,
      fallback: block.label ?? block.text ?? 'Continue',
    );
    return OutlinedButton(
      key: ValueKey<String>(
        'onboarding_block_button_${block.actionId ?? label}',
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: _primaryColor,
        side: BorderSide(color: _primaryColor),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cornerRadius),
        ),
      ),
      onPressed: () {
        final actionId = block.actionId;
        if (actionId != null && actionId.isNotEmpty) {
          widget.onCustomAction?.call(
            actionId,
            Map<String, dynamic>.unmodifiable(_answers),
          );
        } else {
          _handlePrimaryAdvance();
        }
      },
      child: Text(label),
    );
  }
}

Color _parseHexColor(dynamic raw, Color fallback) {
  if (raw is! String) {
    return fallback;
  }
  var hex = raw.trim().replaceFirst('#', '');
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length == 6) {
    hex = 'FF$hex';
  }
  if (hex.length != 8) {
    return fallback;
  }
  final parsed = int.tryParse(hex, radix: 16);
  return parsed != null ? Color(parsed) : fallback;
}
