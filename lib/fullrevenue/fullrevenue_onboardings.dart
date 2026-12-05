import 'dart:convert';

import 'fullrevenue_http.dart';

/// A published onboarding flow returned by FullRevenue.
class FullRevenueOnboarding {
  final String id;
  final String identifier;
  final String name;
  final String? placement;
  final int revision;
  final OnboardingDocument document;

  const FullRevenueOnboarding({
    required this.id,
    required this.identifier,
    required this.name,
    this.placement,
    required this.revision,
    required this.document,
  });

  factory FullRevenueOnboarding.fromJson(Map<String, dynamic> json) =>
      FullRevenueOnboarding(
        id: json['id']?.toString() ?? '',
        identifier: json['identifier']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        placement: json['placement'] as String?,
        revision: (json['revision'] as num?)?.toInt() ?? 1,
        document: OnboardingDocument.fromJson(_asMap(json['document'])),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'identifier': identifier,
    'name': name,
    'placement': placement,
    'revision': revision,
    'document': document.toJson(),
  };
}

/// The declarative onboarding document evaluated by [OnboardingEngine] and
/// rendered by `FullRevenueOnboardingView`.
class OnboardingDocument {
  final int version;
  final String defaultLocale;
  final String? resolvedLocale;
  final Map<String, String> resolvedStrings;
  final Map<String, dynamic> theme;
  final List<OnboardingScreen> screens;
  final List<OnboardingTransition> transitions;
  final Map<String, Map<String, String>> localizations;
  final OnboardingExitAction? exitAction;

  const OnboardingDocument({
    this.version = 1,
    this.defaultLocale = 'en_US',
    this.resolvedLocale,
    this.resolvedStrings = const <String, String>{},
    this.theme = const <String, dynamic>{},
    this.screens = const <OnboardingScreen>[],
    this.transitions = const <OnboardingTransition>[],
    this.localizations = const <String, Map<String, String>>{},
    this.exitAction,
  });

  factory OnboardingDocument.fromJson(Map<String, dynamic> json) {
    final rawLocs = _asMap(json['localizations']);
    final localizations = <String, Map<String, String>>{};
    rawLocs.forEach((locale, table) {
      if (table is Map) {
        final strings = <String, String>{};
        table.forEach((key, value) {
          if (value != null) {
            strings[key.toString()] = value.toString();
          }
        });
        localizations[locale] = strings;
      }
    });

    final rawResolved = _asMap(json['resolved_strings']);
    final resolvedStrings = <String, String>{};
    rawResolved.forEach((key, value) {
      if (value != null) {
        resolvedStrings[key] = value.toString();
      }
    });

    final rawScreens = json['screens'];
    final screens = rawScreens is List
        ? rawScreens
              .whereType<Map>()
              .map(
                (item) =>
                    OnboardingScreen.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : const <OnboardingScreen>[];

    final rawTransitions = json['transitions'];
    final transitions = rawTransitions is List
        ? rawTransitions
              .whereType<Map>()
              .map(
                (item) => OnboardingTransition.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : const <OnboardingTransition>[];

    final rawExit = json['exit_action'];
    final exitAction = rawExit is Map
        ? OnboardingExitAction.fromJson(Map<String, dynamic>.from(rawExit))
        : null;

    return OnboardingDocument(
      version: (json['version'] as num?)?.toInt() ?? 1,
      defaultLocale: json['default_locale'] as String? ?? 'en_US',
      resolvedLocale: json['resolved_locale'] as String?,
      resolvedStrings: resolvedStrings,
      theme: _asMap(json['theme']),
      screens: screens,
      transitions: transitions,
      localizations: localizations,
      exitAction: exitAction,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'default_locale': defaultLocale,
    if (resolvedLocale != null) 'resolved_locale': resolvedLocale,
    if (resolvedStrings.isNotEmpty) 'resolved_strings': resolvedStrings,
    'theme': theme,
    'screens': screens.map((s) => s.toJson()).toList(),
    'transitions': transitions.map((t) => t.toJson()).toList(),
    'localizations': localizations,
    if (exitAction != null) 'exit_action': exitAction!.toJson(),
  };
}

/// One screen inside an [OnboardingDocument].
class OnboardingScreen {
  final String id;
  final String kind;
  final String? titleKey;
  final String? subtitleKey;
  final String? ctaLabelKey;
  final bool skipAllowed;
  final int? autoAdvanceMs;
  final String? answerKey;
  final String? attributeKey;
  final List<OnboardingBlock> blocks;

  const OnboardingScreen({
    required this.id,
    this.kind = 'welcome',
    this.titleKey,
    this.subtitleKey,
    this.ctaLabelKey,
    this.skipAllowed = false,
    this.autoAdvanceMs,
    this.answerKey,
    this.attributeKey,
    this.blocks = const <OnboardingBlock>[],
  });

  factory OnboardingScreen.fromJson(Map<String, dynamic> json) {
    final rawBlocks = json['blocks'];
    final blocks = rawBlocks is List
        ? rawBlocks
              .whereType<Map>()
              .map(
                (item) =>
                    OnboardingBlock.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : const <OnboardingBlock>[];

    return OnboardingScreen(
      id: json['id']?.toString() ?? '',
      kind: json['kind'] as String? ?? 'welcome',
      titleKey: json['title_key'] as String?,
      subtitleKey: json['subtitle_key'] as String?,
      ctaLabelKey: json['cta_label_key'] as String?,
      skipAllowed: json['skip_allowed'] as bool? ?? false,
      autoAdvanceMs: (json['auto_advance_ms'] as num?)?.toInt(),
      answerKey: json['answer_key'] as String?,
      attributeKey: json['attribute_key'] as String?,
      blocks: blocks,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    if (titleKey != null) 'title_key': titleKey,
    if (subtitleKey != null) 'subtitle_key': subtitleKey,
    if (ctaLabelKey != null) 'cta_label_key': ctaLabelKey,
    'skip_allowed': skipAllowed,
    if (autoAdvanceMs != null) 'auto_advance_ms': autoAdvanceMs,
    if (answerKey != null) 'answer_key': answerKey,
    if (attributeKey != null) 'attribute_key': attributeKey,
    'blocks': blocks.map((b) => b.toJson()).toList(),
  };
}

/// One UI block rendered inside an [OnboardingScreen].
class OnboardingBlock {
  final String type;
  final String? textKey;
  final String? text;
  final String? labelKey;
  final String? label;
  final String? placeholderKey;
  final String? placeholder;
  final String? imageUrl;
  final String? answerKey;
  final String? attributeKey;
  final String? permission;
  final String? actionId;
  final String? author;
  final List<String> items;
  final List<OnboardingChoiceOption> options;
  final num? min;
  final num? max;
  final num? step;
  final dynamic defaultValue;
  final double? height;
  final int? autoAdvanceMs;
  final Map<String, dynamic> raw;

  const OnboardingBlock({
    required this.type,
    this.textKey,
    this.text,
    this.labelKey,
    this.label,
    this.placeholderKey,
    this.placeholder,
    this.imageUrl,
    this.answerKey,
    this.attributeKey,
    this.permission,
    this.actionId,
    this.author,
    this.items = const <String>[],
    this.options = const <OnboardingChoiceOption>[],
    this.min,
    this.max,
    this.step,
    this.defaultValue,
    this.height,
    this.autoAdvanceMs,
    this.raw = const <String, dynamic>{},
  });

  factory OnboardingBlock.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems.map((e) => e.toString()).toList()
        : const <String>[];

    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
              .whereType<Map>()
              .map(
                (item) => OnboardingChoiceOption.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : const <OnboardingChoiceOption>[];

    return OnboardingBlock(
      type: json['type'] as String? ?? 'text',
      textKey: json['text_key'] as String?,
      text: json['text'] as String?,
      labelKey: json['label_key'] as String?,
      label: json['label'] as String?,
      placeholderKey: json['placeholder_key'] as String?,
      placeholder: json['placeholder'] as String?,
      imageUrl: (json['image_url'] ?? json['url']) as String?,
      answerKey: json['answer_key'] as String?,
      attributeKey: json['attribute_key'] as String?,
      permission: json['permission'] as String?,
      actionId: json['action_id'] as String?,
      author: json['author'] as String?,
      items: items,
      options: options,
      min: json['min'] as num?,
      max: json['max'] as num?,
      step: json['step'] as num?,
      defaultValue: json['default'],
      height: (json['height'] as num?)?.toDouble(),
      autoAdvanceMs: (json['auto_advance_ms'] as num?)?.toInt(),
      raw: Map<String, dynamic>.from(json),
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type,
    if (textKey != null) 'text_key': textKey,
    if (text != null) 'text': text,
    if (labelKey != null) 'label_key': labelKey,
    if (label != null) 'label': label,
    if (placeholderKey != null) 'placeholder_key': placeholderKey,
    if (placeholder != null) 'placeholder': placeholder,
    if (imageUrl != null) 'image_url': imageUrl,
    if (answerKey != null) 'answer_key': answerKey,
    if (attributeKey != null) 'attribute_key': attributeKey,
    if (permission != null) 'permission': permission,
    if (actionId != null) 'action_id': actionId,
    if (author != null) 'author': author,
    if (items.isNotEmpty) 'items': items,
    if (options.isNotEmpty) 'options': options.map((o) => o.toJson()).toList(),
    if (min != null) 'min': min,
    if (max != null) 'max': max,
    if (step != null) 'step': step,
    if (defaultValue != null) 'default': defaultValue,
    if (height != null) 'height': height,
    if (autoAdvanceMs != null) 'auto_advance_ms': autoAdvanceMs,
  };
}

/// Choice option for `single_choice` and `multi_choice` blocks.
class OnboardingChoiceOption {
  final String id;
  final String? labelKey;
  final String? label;
  final String? emoji;
  final String? descriptionKey;
  final String? description;

  const OnboardingChoiceOption({
    required this.id,
    this.labelKey,
    this.label,
    this.emoji,
    this.descriptionKey,
    this.description,
  });

  factory OnboardingChoiceOption.fromJson(Map<String, dynamic> json) =>
      OnboardingChoiceOption(
        id: json['id']?.toString() ?? '',
        labelKey: json['label_key'] as String?,
        label: json['label'] as String?,
        emoji: json['emoji'] as String?,
        descriptionKey: json['description_key'] as String?,
        description: json['description'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    if (labelKey != null) 'label_key': labelKey,
    if (label != null) 'label': label,
    if (emoji != null) 'emoji': emoji,
    if (descriptionKey != null) 'description_key': descriptionKey,
    if (description != null) 'description': description,
  };
}

/// Conditional transition edge between two screens.
class OnboardingTransition {
  final String fromScreenId;
  final String toScreenId;
  final int priority;
  final OnboardingCondition? condition;

  const OnboardingTransition({
    required this.fromScreenId,
    required this.toScreenId,
    this.priority = 0,
    this.condition,
  });

  factory OnboardingTransition.fromJson(Map<String, dynamic> json) {
    final rawCond = json['condition'];
    return OnboardingTransition(
      fromScreenId: json['from_screen_id']?.toString() ?? '',
      toScreenId: json['to_screen_id']?.toString() ?? '',
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      condition: rawCond is Map
          ? OnboardingCondition.fromJson(Map<String, dynamic>.from(rawCond))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'from_screen_id': fromScreenId,
    'to_screen_id': toScreenId,
    'priority': priority,
    if (condition != null) 'condition': condition!.toJson(),
  };
}

/// Predicate evaluated against collected onboarding answers.
class OnboardingCondition {
  final String op;
  final String? answerKey;
  final dynamic value;

  const OnboardingCondition({required this.op, this.answerKey, this.value});

  factory OnboardingCondition.fromJson(Map<String, dynamic> json) =>
      OnboardingCondition(
        op: json['op'] as String? ?? 'always',
        answerKey: json['answer_key'] as String?,
        value: json['value'],
      );

  Map<String, dynamic> toJson() => {
    'op': op,
    if (answerKey != null) 'answer_key': answerKey,
    if (value != null) 'value': value,
  };
}

/// Action executed when the onboarding reaches the end of its flow.
class OnboardingExitAction {
  final String kind;
  final String? offeringId;
  final String? url;
  final String? actionId;

  const OnboardingExitAction({
    required this.kind,
    this.offeringId,
    this.url,
    this.actionId,
  });

  factory OnboardingExitAction.fromJson(Map<String, dynamic> json) =>
      OnboardingExitAction(
        kind: json['kind'] as String? ?? 'close',
        offeringId: json['offering_id'] as String?,
        url: json['url'] as String?,
        actionId: json['action_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'kind': kind,
    if (offeringId != null) 'offering_id': offeringId,
    if (url != null) 'url': url,
    if (actionId != null) 'action_id': actionId,
  };
}

/// Response returned by `POST /v1/subscribers/{id}/onboardings/{oid}/events`.
class OnboardingEventsResult {
  final int recorded;
  final Map<String, String> syncedAttributes;
  final Map<String, String> paywallCustomVariables;

  const OnboardingEventsResult({
    required this.recorded,
    this.syncedAttributes = const <String, String>{},
    this.paywallCustomVariables = const <String, String>{},
  });

  factory OnboardingEventsResult.fromJson(Map<String, dynamic> json) =>
      OnboardingEventsResult(
        recorded: (json['recorded'] as num?)?.toInt() ?? 0,
        syncedAttributes: _asStringMap(json['synced_attributes']),
        paywallCustomVariables: _asStringMap(json['paywall_custom_variables']),
      );
}

/// Pure Dart onboarding flow evaluation engine mirroring
/// `crates/fr-onboardings/src/engine.rs`.
class OnboardingEngine {
  OnboardingEngine._();

  /// Evaluates the next screen ID given [doc], [currentScreenId], and [answers].
  ///
  /// Rules:
  /// 1. Transitions matching [currentScreenId] are evaluated in ascending
  ///    `priority` order (ties broken by array order). The first transition
  ///    whose condition evaluates to `true` and targets an existing screen wins.
  /// 2. If no transition matches, falls back to the next screen in `screens[]`.
  /// 3. If [currentScreenId] is the last screen (or not found) and no
  ///    transition matches, returns `null` (execute `exitAction`).
  static String? evaluateNextScreen(
    OnboardingDocument doc,
    String currentScreenId,
    Map<String, dynamic> answers,
  ) {
    final screenIds = doc.screens.map((s) => s.id).toList();
    final currentIdx = screenIds.indexOf(currentScreenId);
    if (currentIdx == -1) {
      return null;
    }
    final validScreenIds = screenIds.toSet();

    final indexedMatches = <(int, int, OnboardingTransition)>[];
    for (var i = 0; i < doc.transitions.length; i++) {
      final transition = doc.transitions[i];
      if (transition.fromScreenId == currentScreenId) {
        indexedMatches.add((transition.priority, i, transition));
      }
    }
    indexedMatches.sort((a, b) {
      final cmp = a.$1.compareTo(b.$1);
      return cmp != 0 ? cmp : a.$2.compareTo(b.$2);
    });

    for (final entry in indexedMatches) {
      final transition = entry.$3;
      final cond = transition.condition;
      final condOk = cond == null || _evalCondition(cond, answers);
      if (condOk && validScreenIds.contains(transition.toScreenId)) {
        return transition.toScreenId;
      }
    }

    if (currentIdx + 1 < screenIds.length) {
      return screenIds[currentIdx + 1];
    }
    return null;
  }

  /// Resolves a localization [key] from [doc], checking `resolvedStrings`,
  /// `localizations[resolvedLocale]`, `localizations[defaultLocale]`, and
  /// finally [fallback].
  static String resolveText(
    OnboardingDocument doc,
    String? key, {
    String fallback = '',
  }) {
    if (key == null || key.isEmpty) {
      return fallback;
    }
    final resolved = doc.resolvedStrings[key];
    if (resolved != null && resolved.isNotEmpty) {
      return resolved;
    }
    final resolvedLoc = doc.resolvedLocale;
    if (resolvedLoc != null) {
      final fromResolvedLocale = doc.localizations[resolvedLoc]?[key];
      if (fromResolvedLocale != null && fromResolvedLocale.isNotEmpty) {
        return fromResolvedLocale;
      }
    }
    final fromDefaultLocale = doc.localizations[doc.defaultLocale]?[key];
    if (fromDefaultLocale != null && fromDefaultLocale.isNotEmpty) {
      return fromDefaultLocale;
    }
    return fallback;
  }

  /// Converts onboarding [answers] into string paywall variables matching
  /// `extract_paywall_variables` in `crates/fr-onboardings/src/engine.rs`.
  static Map<String, String> toPaywallVariables(Map<String, dynamic> answers) {
    final out = <String, String>{};
    answers.forEach((key, value) {
      final formatted = _valueToString(value);
      if (formatted != null) {
        out[key] = formatted;
      }
    });
    return out;
  }

  /// Extracts subscriber attributes (`attribute_key -> value`) declared on
  /// screens and blocks in [doc].
  static Map<String, String> extractSubscriberAttributes(
    OnboardingDocument doc,
    Map<String, dynamic> answers,
  ) {
    final out = <String, String>{};
    void collect(String? attrKey, String? answerKey) {
      if (attrKey == null || attrKey.isEmpty || attrKey.startsWith(r'$')) {
        return;
      }
      final lookupKey = (answerKey != null && answerKey.isNotEmpty)
          ? answerKey
          : attrKey;
      final formatted = _valueToString(answers[lookupKey]);
      if (formatted != null) {
        out[attrKey] = formatted;
      }
    }

    for (final screen in doc.screens) {
      collect(screen.attributeKey, screen.answerKey);
      for (final block in screen.blocks) {
        collect(block.attributeKey, block.answerKey);
      }
    }
    return out;
  }

  static bool _evalCondition(
    OnboardingCondition cond,
    Map<String, dynamic> answers,
  ) {
    final op = cond.op;
    if (op == 'always') {
      return true;
    }
    final key = cond.answerKey;
    if (key == null || key.isEmpty) {
      return false;
    }
    final hasActual = answers.containsKey(key);
    final actual = hasActual ? answers[key] : null;
    final expected = cond.value;

    switch (op) {
      case 'exists':
        if (actual == null) {
          return false;
        }
        if (actual is String) {
          return actual.isNotEmpty;
        }
        return true;
      case 'eq':
        return hasActual &&
            actual != null &&
            expected != null &&
            _valuesEqual(actual, expected);
      case 'neq':
        return hasActual &&
            actual != null &&
            expected != null &&
            !_valuesEqual(actual, expected);
      case 'in':
        if (!hasActual || actual == null || expected is! List) {
          return false;
        }
        return expected.any((item) => _valuesEqual(item, actual));
      case 'contains':
        if (!hasActual || actual == null || expected == null) {
          return false;
        }
        if (actual is List) {
          return actual.any((item) => _valuesEqual(item, expected));
        }
        if (actual is String && expected is String) {
          return actual.contains(expected);
        }
        return false;
      case 'gt':
        return actual is num &&
            expected is num &&
            actual.toDouble() > expected.toDouble();
      case 'lt':
        return actual is num &&
            expected is num &&
            actual.toDouble() < expected.toDouble();
      default:
        return false;
    }
  }

  static bool _valuesEqual(dynamic a, dynamic b) {
    if (a is num && b is num) {
      return a.toDouble() == b.toDouble();
    }
    if (a is List && b is List) {
      if (a.length != b.length) {
        return false;
      }
      for (var i = 0; i < a.length; i++) {
        if (!_valuesEqual(a[i], b[i])) {
          return false;
        }
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) {
        return false;
      }
      for (final key in a.keys) {
        if (!b.containsKey(key) || !_valuesEqual(a[key], b[key])) {
          return false;
        }
      }
      return true;
    }
    return a == b;
  }

  static String? _valueToString(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is String) {
      return value;
    }
    if (value is bool) {
      return value.toString();
    }
    if (value is num) {
      return value.toString();
    }
    if (value is List) {
      final parts = value.map(_valueToString).whereType<String>().toList();
      return parts.isEmpty ? null : parts.join(',');
    }
    if (value is Map) {
      return jsonEncode(value);
    }
    return value.toString();
  }
}

/// Client for FullRevenue's Adapty-style Onboardings SDK endpoints.
class FullRevenueOnboardings {
  final String? _baseUrl;
  final String? _apiKey;
  final FullRevenueHttpTransport? _transport;

  /// Creates an onboardings client.
  ///
  /// When [baseUrl] or [apiKey] are omitted, the active connection configured
  /// via `FullRevenueConnect.configureDynamic` is used.
  FullRevenueOnboardings({
    String? baseUrl,
    String? apiKey,
    FullRevenueHttpTransport? transport,
  }) : _baseUrl = baseUrl != null ? normalizeFullRevenueBaseUrl(baseUrl) : null,
       _apiKey = apiKey,
       _transport = transport;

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

  /// Fetches the active published onboarding for [appUserId] and optional
  /// [placement] / [locale].
  ///
  /// Calls `GET <baseUrl>/v1/subscribers/<encodedUserId>/onboardings`.
  Future<FullRevenueOnboarding?> fetch({
    required String appUserId,
    String? placement,
    String? locale,
  }) async {
    final encodedUser = Uri.encodeComponent(appUserId);
    final queryParams = <String, String>{};
    if (placement != null && placement.isNotEmpty) {
      queryParams['placement'] = placement;
    }
    if (locale != null && locale.isNotEmpty) {
      queryParams['locale'] = locale;
    }
    final baseUri = Uri.parse(
      '$_resolvedBaseUrl/v1/subscribers/$encodedUser/onboardings',
    );
    final uri = queryParams.isEmpty
        ? baseUri
        : baseUri.replace(queryParameters: queryParams);

    final response = await _resolvedTransport(
      method: 'GET',
      uri: uri,
      headers: {
        'Authorization': 'Bearer $_resolvedApiKey',
        'Accept': 'application/json',
      },
    );
    final decoded = decodeFullRevenueJsonObject(response, uri);
    final rawOnboarding = decoded['onboarding'];
    if (rawOnboarding is! Map) {
      return null;
    }
    return FullRevenueOnboarding.fromJson(
      Map<String, dynamic>.from(rawOnboarding),
    );
  }

  /// Submits onboarding funnel [events] and optional quiz [answers] for
  /// automatic subscriber attribute syncing and paywall custom variables.
  ///
  /// Calls `POST <baseUrl>/v1/subscribers/<encodedUserId>/onboardings/<onboardingId>/events`.
  Future<OnboardingEventsResult> submitEvents({
    required String appUserId,
    required String onboardingId,
    required List<Map<String, dynamic>> events,
    Map<String, dynamic>? answers,
    bool isSandbox = false,
  }) async {
    final encodedUser = Uri.encodeComponent(appUserId);
    final encodedOnboarding = Uri.encodeComponent(onboardingId);
    final uri = Uri.parse(
      '$_resolvedBaseUrl/v1/subscribers/$encodedUser/onboardings/$encodedOnboarding/events',
    );

    final payload = <String, dynamic>{
      'events': events,
      if (answers != null) 'answers': answers,
    };
    final headers = <String, String>{
      'Authorization': 'Bearer $_resolvedApiKey',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (isSandbox) 'X-Is-Sandbox': 'true',
    };

    final response = await _resolvedTransport(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: jsonEncode(payload),
    );
    final decoded = decodeFullRevenueJsonObject(response, uri);
    return OnboardingEventsResult.fromJson(decoded);
  }
}

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

Map<String, String> _asStringMap(dynamic value) {
  if (value is! Map) {
    return const <String, String>{};
  }
  final out = <String, String>{};
  value.forEach((key, val) {
    if (val != null) {
      out[key.toString()] = val.toString();
    }
  });
  return out;
}
