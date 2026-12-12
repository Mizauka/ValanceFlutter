import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart' show VlDockStyle;

import '../engine/index.dart' show JournalGroup;
import '../services/app_log.dart';
import '../services/database/valence_database.dart';
import 'legacy_prefs_migration.dart';

enum VlFontScalePreference {
  percent75('75', 0.75),
  percent100('100', 1.0),
  percent125('125', 1.25),
  percent150('150', 1.5),
  system('system', null);

  const VlFontScalePreference(this.id, this.percent);

  final String id;
  final double? percent;

  static VlFontScalePreference fromId(String? raw) {
    for (final value in VlFontScalePreference.values) {
      if (value.id == raw) return value;
    }
    return VlFontScalePreference.percent100;
  }
}

enum HrtTargetMode {
  none('none'),
  feminizing('feminizing'),
  masculinizing('masculinizing');

  const HrtTargetMode(this.id);
  final String id;

  static HrtTargetMode fromId(String? raw) {
    for (final v in HrtTargetMode.values) {
      if (v.id == raw) return v;
    }
    return HrtTargetMode.none;
  }
}

enum HrtTargetZone { below, low, mid, high, above }

class HrtTargetBands {
  const HrtTargetBands({
    required this.lowMin,
    required this.lowMax,
    required this.midMin,
    required this.midMax,
    required this.highMin,
    required this.highMax,
  });

  final double lowMin;
  final double lowMax;
  final double midMin;
  final double midMax;
  final double highMin;
  final double highMax;

  HrtTargetBands copyWith({
    double? lowMin,
    double? lowMax,
    double? midMin,
    double? midMax,
    double? highMin,
    double? highMax,
  }) => HrtTargetBands(
    lowMin: lowMin ?? this.lowMin,
    lowMax: lowMax ?? this.lowMax,
    midMin: midMin ?? this.midMin,
    midMax: midMax ?? this.midMax,
    highMin: highMin ?? this.highMin,
    highMax: highMax ?? this.highMax,
  );

  factory HrtTargetBands.fromJson(
    Map<String, dynamic>? raw,
    HrtTargetBands fallback,
  ) {
    double pick(String key, double def) {
      final v = raw?[key];
      if (v is num && v.isFinite && v >= 0) return v.toDouble();
      return def;
    }

    return HrtTargetBands(
      lowMin: pick('lowMin', fallback.lowMin),
      lowMax: pick('lowMax', fallback.lowMax),
      midMin: pick('midMin', fallback.midMin),
      midMax: pick('midMax', fallback.midMax),
      highMin: pick('highMin', fallback.highMin),
      highMax: pick('highMax', fallback.highMax),
    );
  }

  Map<String, dynamic> toJson() => {
    'lowMin': lowMin,
    'lowMax': lowMax,
    'midMin': midMin,
    'midMax': midMax,
    'highMin': highMin,
    'highMax': highMax,
  };
}

class ActiveHrtTarget {
  const ActiveHrtTarget({
    required this.mode,
    required this.groupId,
    required this.unit,
    required this.bands,
  });

  final HrtTargetMode mode;
  final String groupId;
  final String unit;
  final HrtTargetBands bands;
}

const HrtTargetBands kDefaultFeminizingBands = HrtTargetBands(
  lowMin: 50,
  lowMax: 100,
  midMin: 100,
  midMax: 200,
  highMin: 200,
  highMax: 350,
);

const HrtTargetBands kDefaultMasculinizingBands = HrtTargetBands(
  lowMin: 300,
  lowMax: 450,
  midMin: 450,
  midMax: 700,
  highMin: 700,
  highMax: 1000,
);

HrtTargetZone evaluateHrtTargetZone(
  double valueInTargetUnit,
  HrtTargetBands b,
) {
  if (valueInTargetUnit < b.lowMin) return HrtTargetZone.below;
  if (valueInTargetUnit < b.lowMax) return HrtTargetZone.low;
  if (valueInTargetUnit < b.midMax) return HrtTargetZone.mid;
  if (valueInTargetUnit <= b.highMax) return HrtTargetZone.high;
  return HrtTargetZone.above;
}

enum MobileHomeStyle {
  timeline('timeline'),
  dashboard('dashboard');

  const MobileHomeStyle(this.id);
  final String id;

  static MobileHomeStyle fromId(String? raw) {
    for (final v in MobileHomeStyle.values) {
      if (v.id == raw) return v;
    }
    return MobileHomeStyle.timeline;
  }
}

/// User preference for mobile bottom dock & sheet style.
///
/// - [auto]: Uses [VlDockStyle.flush] on square screens or devices without a
///   reported hardware corner radius (`<= 0.5`), and [VlDockStyle.floating] on
///   rounded-corner displays.
/// - [floating]: Always uses the floating capsule dock & rounded sheet.
/// - [flush]: Always uses the edge-to-edge flat non-floating bar & sheet.
enum MobileDockStylePreference {
  auto('auto'),
  floating('floating'),
  flush('flush');

  const MobileDockStylePreference(this.id);
  final String id;

  static MobileDockStylePreference fromId(String? raw) {
    for (final v in MobileDockStylePreference.values) {
      if (v.id == raw) return v;
    }
    return MobileDockStylePreference.auto;
  }

  VlDockStyle resolve({required double deviceCornerRadius}) => switch (this) {
    MobileDockStylePreference.floating => VlDockStyle.floating,
    MobileDockStylePreference.flush => VlDockStyle.flush,
    MobileDockStylePreference.auto =>
      deviceCornerRadius > 0.5 ? VlDockStyle.floating : VlDockStyle.flush,
  };
}

enum UsageFocus {
  comprehensive('comprehensive'),
  feelingsOnly('feelings_only');

  const UsageFocus(this.id);
  final String id;

  static UsageFocus fromId(String? raw) {
    if (raw == UsageFocus.feelingsOnly.id) return UsageFocus.feelingsOnly;
    // Legacy values ('hrt', 'medication', 'comprehensive', null) map cleanly
    // to hybrid/comprehensive mode so existing users keep full tracking.
    return UsageFocus.comprehensive;
  }
}

enum HomeCardId {
  pk('pk'),
  subjectiveEffect('subjective_effect'),
  targetOccupancy('target_occupancy'),
  stateNotes('state_notes'),
  todayDoses('today_doses'),
  usageStats('usage_stats'),
  tolerancePreview('tolerance_preview');

  const HomeCardId(this.id);
  final String id;

  static HomeCardId? fromId(String? raw) {
    for (final v in HomeCardId.values) {
      if (v.id == raw) return v;
    }
    return null;
  }
}

/// FlClash-inspired card width span across responsive Curve breakpoints:
/// - [third]: 1/3 width on wide desktop (`>= 1060px`), 1/2 on medium (`640-1059px`)
/// - [half]: 1/2 width on medium & wide desktop (2 cards side-by-side)
/// - [wide]: 2/3 width on wide desktop, full on medium & compact
/// - [full]: 100% full width across all breakpoints
enum HomeCardSpan {
  third('third'),
  half('half'),
  wide('wide'),
  full('full');

  const HomeCardSpan(this.id);
  final String id;

  static HomeCardSpan? fromId(String? raw) {
    for (final v in HomeCardSpan.values) {
      if (v.id == raw) return v;
    }
    return null;
  }
}

class HomeLayoutConfig {
  const HomeLayoutConfig({
    required this.order,
    required this.hidden,
    required this.spans,
  });

  final List<HomeCardId> order;
  final Set<HomeCardId> hidden;
  final Map<HomeCardId, HomeCardSpan> spans;

  HomeCardSpan spanOf(HomeCardId id) => spans[id] ?? HomeCardSpan.half;

  bool isHidden(HomeCardId id) => hidden.contains(id);

  HomeLayoutConfig copyWith({
    List<HomeCardId>? order,
    Set<HomeCardId>? hidden,
    Map<HomeCardId, HomeCardSpan>? spans,
  }) => HomeLayoutConfig(
    order: order ?? this.order,
    hidden: hidden ?? this.hidden,
    spans: spans ?? this.spans,
  );

  factory HomeLayoutConfig.fromJson(
    Map<String, dynamic>? raw,
    HomeLayoutConfig fallback,
  ) {
    if (raw == null) return fallback;
    final parsedOrder = <HomeCardId>[];
    final seen = <HomeCardId>{};
    if (raw['order'] is List) {
      for (final item in raw['order'] as List) {
        final id = HomeCardId.fromId(item?.toString());
        if (id != null && seen.add(id)) {
          parsedOrder.add(id);
        }
      }
    }
    for (final id in fallback.order) {
      if (seen.add(id)) parsedOrder.add(id);
    }

    final parsedHidden = <HomeCardId>{};
    if (raw['hidden'] is List) {
      for (final item in raw['hidden'] as List) {
        final id = HomeCardId.fromId(item?.toString());
        if (id != null) parsedHidden.add(id);
      }
    } else {
      parsedHidden.addAll(fallback.hidden);
    }

    final parsedSpans = Map<HomeCardId, HomeCardSpan>.from(fallback.spans);
    if (raw['spans'] is Map) {
      (raw['spans'] as Map).forEach((k, v) {
        final id = HomeCardId.fromId(k?.toString());
        final sp = HomeCardSpan.fromId(v?.toString());
        if (id != null && sp != null) {
          parsedSpans[id] = sp;
        }
      });
    }

    return HomeLayoutConfig(
      order: List<HomeCardId>.unmodifiable(parsedOrder),
      hidden: Set<HomeCardId>.unmodifiable(parsedHidden),
      spans: Map<HomeCardId, HomeCardSpan>.unmodifiable(parsedSpans),
    );
  }

  Map<String, dynamic> toJson() => {
    'order': [for (final id in order) id.id],
    'hidden': [for (final id in hidden) id.id],
    'spans': {for (final e in spans.entries) e.key.id: e.value.id},
  };
}

const HomeLayoutConfig kDefaultMobileHomeLayout = HomeLayoutConfig(
  order: [
    HomeCardId.pk,
    HomeCardId.subjectiveEffect,
    HomeCardId.targetOccupancy,
    HomeCardId.stateNotes,
    HomeCardId.todayDoses,
    HomeCardId.usageStats,
    HomeCardId.tolerancePreview,
  ],
  hidden: {},
  spans: {
    HomeCardId.pk: HomeCardSpan.full,
    HomeCardId.subjectiveEffect: HomeCardSpan.full,
    HomeCardId.targetOccupancy: HomeCardSpan.full,
    HomeCardId.stateNotes: HomeCardSpan.full,
    HomeCardId.todayDoses: HomeCardSpan.full,
    HomeCardId.usageStats: HomeCardSpan.half,
    HomeCardId.tolerancePreview: HomeCardSpan.half,
  },
);

const HomeLayoutConfig kDefaultDesktopHomeLayout = HomeLayoutConfig(
  order: [
    HomeCardId.pk,
    HomeCardId.subjectiveEffect,
    HomeCardId.targetOccupancy,
    HomeCardId.usageStats,
    HomeCardId.tolerancePreview,
    HomeCardId.stateNotes,
    HomeCardId.todayDoses,
  ],
  hidden: {HomeCardId.todayDoses},
  spans: {
    HomeCardId.pk: HomeCardSpan.half,
    HomeCardId.subjectiveEffect: HomeCardSpan.half,
    HomeCardId.targetOccupancy: HomeCardSpan.half,
    HomeCardId.usageStats: HomeCardSpan.half,
    HomeCardId.tolerancePreview: HomeCardSpan.half,
    HomeCardId.stateNotes: HomeCardSpan.half,
    HomeCardId.todayDoses: HomeCardSpan.half,
  },
);

class AppPreferencesStore extends ChangeNotifier {
  static const String storageKey = 'valence-app-preferences-v1';

  /// Bump when a new major release introduces first-launch onboarding steps
  /// that users upgrading from an older version should review once.
  static const int currentOnboardingVersion = 1;

  bool _disclaimerAccepted = false;
  int _onboardingCompletedVersion = 0;
  UsageFocus _usageFocus = UsageFocus.comprehensive;
  bool _inventoryAutoDeduct = true;
  bool _journalDisclaimerAccepted = false;
  bool _showJournalDrugs = false;
  final Set<JournalGroup> _enabledJournalGroups = {};
  final Set<JournalGroup> _acceptedJournalGroups = {};
  bool _blackZoneUnlocked = false;
  bool _minimizeToTray = true;
  bool _toleranceAttenuationEnabled = true;
  bool _showEffectCurve = true;
  VlFontScalePreference _fontScale = VlFontScalePreference.percent100;
  HrtTargetMode _mode = HrtTargetMode.none;
  HrtTargetBands _feminizing = kDefaultFeminizingBands;
  HrtTargetBands _masculinizing = kDefaultMasculinizingBands;
  HomeLayoutConfig _mobileHomeLayout = kDefaultMobileHomeLayout;
  HomeLayoutConfig _desktopHomeLayout = kDefaultDesktopHomeLayout;
  MobileHomeStyle _mobileHomeStyle = MobileHomeStyle.timeline;
  MobileDockStylePreference _mobileDockStyle = MobileDockStylePreference.auto;
  bool _timelineShowStateNotes = true;
  bool _timelineShowToleranceCard = true;
  bool _blurInBackground = true;
  final List<String> _customFeelingTags = [];
  ValenceDatabase? _db;
  bool _ownsDb = false;

  bool get disclaimerAccepted => _disclaimerAccepted;
  int get onboardingCompletedVersion => _onboardingCompletedVersion;
  bool get needsOnboarding =>
      !_disclaimerAccepted ||
      _onboardingCompletedVersion < currentOnboardingVersion;
  UsageFocus get usageFocus => _usageFocus;
  bool get isFeelingsOnlyMode => _usageFocus == UsageFocus.feelingsOnly;
  bool get inventoryAutoDeduct => _inventoryAutoDeduct;
  bool get journalDisclaimerAccepted => _journalDisclaimerAccepted;
  bool get showJournalDrugs => _showJournalDrugs;
  bool get minimizeToTray => _minimizeToTray;
  bool get toleranceAttenuationEnabled => _toleranceAttenuationEnabled;
  bool get showEffectCurve => _showEffectCurve;
  VlFontScalePreference get fontScalePreference => _fontScale;
  bool get blackZoneUnlocked => _blackZoneUnlocked;

  Set<JournalGroup> get enabledJournalGroups =>
      Set<JournalGroup>.unmodifiable(_enabledJournalGroups);

  bool get anyJournalGroupEnabled => _enabledJournalGroups.isNotEmpty;

  bool isJournalGroupEnabled(JournalGroup group) =>
      _enabledJournalGroups.contains(group);

  bool isJournalGroupAccepted(JournalGroup group) =>
      _acceptedJournalGroups.contains(group);
  HrtTargetMode get hrtTargetMode => _mode;
  HrtTargetBands get feminizingBands => _feminizing;
  HrtTargetBands get masculinizingBands => _masculinizing;
  HomeLayoutConfig get mobileHomeLayout => _mobileHomeLayout;
  HomeLayoutConfig get desktopHomeLayout => _desktopHomeLayout;
  MobileHomeStyle get mobileHomeStyle => _mobileHomeStyle;
  MobileDockStylePreference get mobileDockStyle => _mobileDockStyle;
  bool get timelineShowStateNotes => _timelineShowStateNotes;
  bool get timelineShowToleranceCard => _timelineShowToleranceCard;
  bool get blurInBackground => _blurInBackground;
  List<String> get customFeelingTags =>
      List<String>.unmodifiable(_customFeelingTags);

  HomeLayoutConfig homeLayoutFor({required bool isDesktop}) =>
      isDesktop ? _desktopHomeLayout : _mobileHomeLayout;

  ActiveHrtTarget? get activeHrtTarget {
    if (_mode == HrtTargetMode.feminizing) {
      return ActiveHrtTarget(
        mode: HrtTargetMode.feminizing,
        groupId: 'E2',
        unit: 'pg/mL',
        bands: _feminizing,
      );
    }
    if (_mode == HrtTargetMode.masculinizing) {
      return ActiveHrtTarget(
        mode: HrtTargetMode.masculinizing,
        groupId: 'T',
        unit: 'ng/dL',
        bands: _masculinizing,
      );
    }
    return null;
  }

  void resetForLock() {
    _disclaimerAccepted = false;
    _onboardingCompletedVersion = 0;
    _usageFocus = UsageFocus.comprehensive;
    _inventoryAutoDeduct = true;
    _journalDisclaimerAccepted = false;
    _showJournalDrugs = false;
    _enabledJournalGroups.clear();
    _acceptedJournalGroups.clear();
    _blackZoneUnlocked = false;
    _customFeelingTags.clear();
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
    }
    _db = null;
    _ownsDb = false;
    notifyListeners();
  }

  Future<void> init([
    SharedPreferences? prefs,
    ValenceDatabase? database,
  ]) async {
    if (database != null) {
      _db = database;
      _ownsDb = false;
    } else if (_db == null) {
      _db = ValenceDatabase.inMemory();
      _ownsDb = true;
    }
    if (prefs != null) {
      await LegacyPrefsMigration.migrateIfNeeded(_db!, prefs);
    } else if (_ownsDb) {
      final sp = await SharedPreferences.getInstance();
      await LegacyPrefsMigration.migrateIfNeeded(_db!, sp);
    }
    final raw = await _db!.getKv(ValenceDatabase.kvAppPreferences);
    if (raw == null || raw.isEmpty) {
      // Fresh install: require full-screen onboarding + per-library disclaimer
      // confirmation before enabling psychoactive substance groups.
      return;
    }
    try {
      final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _disclaimerAccepted = parsed['disclaimerAccepted'] == true;
      _onboardingCompletedVersion =
          (parsed['onboardingCompletedVersion'] as num?)?.toInt() ?? 0;
      if (parsed.containsKey('usageFocus')) {
        _usageFocus = UsageFocus.fromId(parsed['usageFocus']?.toString());
      }
      if (parsed.containsKey('inventoryAutoDeduct')) {
        _inventoryAutoDeduct = parsed['inventoryAutoDeduct'] != false;
      }
      _journalDisclaimerAccepted = parsed['journalDisclaimerAccepted'] == true;
      _showJournalDrugs = parsed['showJournalDrugs'] == true;
      _blackZoneUnlocked = parsed['blackZoneUnlocked'] == true;
      _fontScale = VlFontScalePreference.fromId(
        parsed['fontScale']?.toString(),
      );
      _enabledJournalGroups
        ..clear()
        ..addAll(
          (parsed['journalGroups'] as List? ?? const [])
              .map((raw) => JournalGroup.fromId(raw?.toString()))
              .whereType<JournalGroup>(),
        );
      _acceptedJournalGroups
        ..clear()
        ..addAll(
          (parsed['acceptedJournalGroups'] as List? ?? const [])
              .map((raw) => JournalGroup.fromId(raw?.toString()))
              .whereType<JournalGroup>(),
        );
      if (_showJournalDrugs && _enabledJournalGroups.isEmpty) {
        _enabledJournalGroups.addAll([
          JournalGroup.common,
          JournalGroup.prescription,
          JournalGroup.chinaClass2,
          JournalGroup.chinaClass1,
        ]);
      }
      // The black-zone switch is session-gated unless the category itself was
      // left enabled. On the next launch an unused unlock disappears again.
      if (_enabledJournalGroups.contains(JournalGroup.blackZone)) {
        _blackZoneUnlocked = true;
      } else {
        _blackZoneUnlocked = false;
      }
      if (parsed.containsKey('minimizeToTray')) {
        _minimizeToTray = parsed['minimizeToTray'] == true;
      }
      if (parsed.containsKey('toleranceAttenuationEnabled')) {
        _toleranceAttenuationEnabled =
            parsed['toleranceAttenuationEnabled'] != false;
      }
      if (parsed.containsKey('showEffectCurve')) {
        _showEffectCurve = parsed['showEffectCurve'] != false;
      }
      final hrtRaw = parsed['hrtTarget'];
      if (hrtRaw is Map) {
        final hrt = Map<String, dynamic>.from(hrtRaw);
        _mode = HrtTargetMode.fromId(hrt['mode']?.toString());
        _feminizing = HrtTargetBands.fromJson(
          hrt['feminizing'] is Map
              ? Map<String, dynamic>.from(hrt['feminizing'] as Map)
              : null,
          kDefaultFeminizingBands,
        );
        _masculinizing = HrtTargetBands.fromJson(
          hrt['masculinizing'] is Map
              ? Map<String, dynamic>.from(hrt['masculinizing'] as Map)
              : null,
          kDefaultMasculinizingBands,
        );
      }
      if (parsed['homeLayoutMobile'] is Map) {
        _mobileHomeLayout = HomeLayoutConfig.fromJson(
          Map<String, dynamic>.from(parsed['homeLayoutMobile'] as Map),
          kDefaultMobileHomeLayout,
        );
      }
      if (parsed['homeLayoutDesktop'] is Map) {
        _desktopHomeLayout = HomeLayoutConfig.fromJson(
          Map<String, dynamic>.from(parsed['homeLayoutDesktop'] as Map),
          kDefaultDesktopHomeLayout,
        );
      }
      if (parsed.containsKey('mobileHomeStyle')) {
        _mobileHomeStyle = MobileHomeStyle.fromId(
          parsed['mobileHomeStyle']?.toString(),
        );
      }
      if (parsed.containsKey('mobileDockStyle')) {
        _mobileDockStyle = MobileDockStylePreference.fromId(
          parsed['mobileDockStyle']?.toString(),
        );
      }
      if (parsed.containsKey('timelineShowStateNotes')) {
        _timelineShowStateNotes = parsed['timelineShowStateNotes'] != false;
      }
      if (parsed.containsKey('timelineShowToleranceCard')) {
        _timelineShowToleranceCard =
            parsed['timelineShowToleranceCard'] != false;
      }
      if (parsed.containsKey('blurInBackground')) {
        _blurInBackground = parsed['blurInBackground'] != false;
      }
      if (parsed['customFeelingTags'] is List) {
        _customFeelingTags
          ..clear()
          ..addAll(
            (parsed['customFeelingTags'] as List)
                .map((e) => e?.toString().trim() ?? '')
                .where((s) => s.isNotEmpty),
          );
      }
      notifyListeners();
    } on Object catch (e) {
      appLog('AppPreferencesStore.init failed to parse preferences: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final db = _db;
      if (db == null || db.isClosed) return;
      await db.setKv(
        ValenceDatabase.kvAppPreferences,
        jsonEncode({
          'disclaimerAccepted': _disclaimerAccepted,
          'onboardingCompletedVersion': _onboardingCompletedVersion,
          'usageFocus': _usageFocus.id,
          'inventoryAutoDeduct': _inventoryAutoDeduct,
          'journalDisclaimerAccepted': _journalDisclaimerAccepted,
          'showJournalDrugs': _showJournalDrugs,
          'journalGroups': _enabledJournalGroups
              .map((group) => group.id)
              .toList(),
          'acceptedJournalGroups': _acceptedJournalGroups
              .map((group) => group.id)
              .toList(),
          'blackZoneUnlocked': _blackZoneUnlocked,
          'minimizeToTray': _minimizeToTray,
          'toleranceAttenuationEnabled': _toleranceAttenuationEnabled,
          'showEffectCurve': _showEffectCurve,
          'fontScale': _fontScale.id,
          'hrtTarget': {
            'mode': _mode.id,
            'feminizing': _feminizing.toJson(),
            'masculinizing': _masculinizing.toJson(),
          },
          'homeLayoutMobile': _mobileHomeLayout.toJson(),
          'homeLayoutDesktop': _desktopHomeLayout.toJson(),
          'mobileHomeStyle': _mobileHomeStyle.id,
          'mobileDockStyle': _mobileDockStyle.id,
          'timelineShowStateNotes': _timelineShowStateNotes,
          'timelineShowToleranceCard': _timelineShowToleranceCard,
          'blurInBackground': _blurInBackground,
          'customFeelingTags': List<String>.from(_customFeelingTags),
        }),
      );
    } on Object catch (e) {
      if (_db == null || _db!.isClosed) return;
      appLog('AppPreferencesStore._persist failed: $e');
    }
  }

  @override
  void dispose() {
    if (_ownsDb && _db != null) {
      unawaited(_db!.close());
      _db = null;
    }
    super.dispose();
  }

  void setFontScalePreference(VlFontScalePreference value) {
    if (_fontScale == value) return;
    _fontScale = value;
    notifyListeners();
    _persist();
  }

  void setMobileHomeStyle(MobileHomeStyle style) {
    if (_mobileHomeStyle == style) return;
    _mobileHomeStyle = style;
    notifyListeners();
    _persist();
  }

  void setMobileDockStyle(MobileDockStylePreference style) {
    if (_mobileDockStyle == style) return;
    _mobileDockStyle = style;
    notifyListeners();
    _persist();
  }

  void setTimelineShowStateNotes(bool enabled) {
    if (_timelineShowStateNotes == enabled) return;
    _timelineShowStateNotes = enabled;
    notifyListeners();
    _persist();
  }

  void setTimelineShowToleranceCard(bool enabled) {
    if (_timelineShowToleranceCard == enabled) return;
    _timelineShowToleranceCard = enabled;
    notifyListeners();
    _persist();
  }

  void acceptDisclaimer() {
    if (_disclaimerAccepted) return;
    _disclaimerAccepted = true;
    notifyListeners();
    _persist();
  }

  void completeOnboarding() {
    if (_disclaimerAccepted &&
        _onboardingCompletedVersion >= currentOnboardingVersion) {
      return;
    }
    _disclaimerAccepted = true;
    _onboardingCompletedVersion = currentOnboardingVersion;
    notifyListeners();
    _persist();
  }

  void resetOnboardingForReplay() {
    _onboardingCompletedVersion = 0;
    notifyListeners();
    _persist();
  }

  void setUsageFocus(UsageFocus focus, {bool applyPresets = true}) {
    _usageFocus = focus;
    if (applyPresets) {
      switch (focus) {
        case UsageFocus.comprehensive:
          _mobileHomeStyle = MobileHomeStyle.timeline;
          _showEffectCurve = true;
          _toleranceAttenuationEnabled = true;
          _timelineShowStateNotes = true;
          _timelineShowToleranceCard = true;
          _inventoryAutoDeduct = true;
        case UsageFocus.feelingsOnly:
          _mode = HrtTargetMode.none;
          _mobileHomeStyle = MobileHomeStyle.timeline;
          _showEffectCurve = false;
          _toleranceAttenuationEnabled = false;
          _timelineShowStateNotes = true;
          _timelineShowToleranceCard = false;
          _inventoryAutoDeduct = false;
      }
    }
    notifyListeners();
    _persist();
  }

  String? addCustomFeelingTag(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return null;
    final clipped = cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned;
    final lower = clipped.toLowerCase();
    for (final existing in _customFeelingTags) {
      if (existing.toLowerCase() == lower) return existing;
    }
    if (_customFeelingTags.length >= 40) {
      _customFeelingTags.removeAt(0);
    }
    _customFeelingTags.add(clipped);
    notifyListeners();
    _persist();
    return clipped;
  }

  void removeCustomFeelingTag(String tag) {
    if (!_customFeelingTags.remove(tag)) return;
    notifyListeners();
    _persist();
  }

  void setInventoryAutoDeduct(bool enabled) {
    if (_inventoryAutoDeduct == enabled) return;
    _inventoryAutoDeduct = enabled;
    notifyListeners();
    _persist();
  }

  void acceptJournalDisclaimer() {
    if (_journalDisclaimerAccepted) return;
    _journalDisclaimerAccepted = true;
    notifyListeners();
    _persist();
  }

  void setShowJournalDrugs(bool enabled) {
    if (_showJournalDrugs == enabled &&
        (enabled ? anyJournalGroupEnabled : _enabledJournalGroups.isEmpty)) {
      return;
    }
    _showJournalDrugs = enabled;
    if (enabled) {
      // Legacy callers enabled the whole Journal library; keep that behavior
      // for migration, but never expose the black-zone group implicitly.
      _enabledJournalGroups.addAll([
        JournalGroup.common,
        JournalGroup.prescription,
        JournalGroup.chinaClass2,
        JournalGroup.chinaClass1,
      ]);
    } else {
      _enabledJournalGroups.clear();
    }
    notifyListeners();
    _persist();
  }

  void setJournalGroupEnabled(JournalGroup group, bool enabled) {
    final changed = enabled
        ? _enabledJournalGroups.add(group)
        : _enabledJournalGroups.remove(group);
    if (!changed) return;
    if (enabled) {
      _acceptedJournalGroups.add(group);
      _journalDisclaimerAccepted = true;
    }
    _showJournalDrugs = _enabledJournalGroups.isNotEmpty;
    notifyListeners();
    _persist();
  }

  void acceptJournalGroupDisclaimer(JournalGroup group) {
    if (!_acceptedJournalGroups.add(group)) return;
    notifyListeners();
    _persist();
  }

  void unlockAdvancedSettings() {
    if (_blackZoneUnlocked) return;
    _blackZoneUnlocked = true;
    notifyListeners();
    _persist();
  }

  void setMinimizeToTray(bool enabled) {
    if (_minimizeToTray == enabled) return;
    _minimizeToTray = enabled;
    notifyListeners();
    _persist();
  }

  void setBlurInBackground(bool enabled) {
    if (_blurInBackground == enabled) return;
    _blurInBackground = enabled;
    notifyListeners();
    _persist();
  }

  void setToleranceAttenuationEnabled(bool enabled) {
    if (_toleranceAttenuationEnabled == enabled) return;
    _toleranceAttenuationEnabled = enabled;
    notifyListeners();
    _persist();
  }

  void setShowEffectCurve(bool enabled) {
    if (_showEffectCurve == enabled) return;
    _showEffectCurve = enabled;
    notifyListeners();
    _persist();
  }

  void setHrtTargetMode(HrtTargetMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    _persist();
  }

  void updateHrtTargetBands(
    HrtTargetMode mode, {
    double? lowMin,
    double? lowMax,
    double? midMin,
    double? midMax,
    double? highMin,
    double? highMax,
  }) {
    if (mode == HrtTargetMode.feminizing) {
      _feminizing = _feminizing.copyWith(
        lowMin: lowMin,
        lowMax: lowMax,
        midMin: midMin,
        midMax: midMax,
        highMin: highMin,
        highMax: highMax,
      );
    } else if (mode == HrtTargetMode.masculinizing) {
      _masculinizing = _masculinizing.copyWith(
        lowMin: lowMin,
        lowMax: lowMax,
        midMin: midMin,
        midMax: midMax,
        highMin: highMin,
        highMax: highMax,
      );
    } else {
      return;
    }
    notifyListeners();
    _persist();
  }

  void resetHrtTargetBands(HrtTargetMode mode) {
    if (mode == HrtTargetMode.feminizing) {
      _feminizing = kDefaultFeminizingBands;
    } else if (mode == HrtTargetMode.masculinizing) {
      _masculinizing = kDefaultMasculinizingBands;
    } else {
      return;
    }
    notifyListeners();
    _persist();
  }

  void _updateHomeLayout(
    bool isDesktop,
    HomeLayoutConfig Function(HomeLayoutConfig current) transform,
  ) {
    final cur = isDesktop ? _desktopHomeLayout : _mobileHomeLayout;
    final next = transform(cur);
    if (isDesktop) {
      _desktopHomeLayout = next;
    } else {
      _mobileHomeLayout = next;
    }
    notifyListeners();
    _persist();
  }

  void reorderHomeCards({
    required bool isDesktop,
    required HomeCardId dragged,
    required HomeCardId target,
  }) {
    if (dragged == target) return;
    _updateHomeLayout(isDesktop, (cur) {
      final list = List<HomeCardId>.from(cur.order);
      final fromIdx = list.indexOf(dragged);
      final toIdx = list.indexOf(target);
      if (fromIdx < 0 || toIdx < 0) return cur;
      list.removeAt(fromIdx);
      list.insert(toIdx, dragged);
      return cur.copyWith(order: List<HomeCardId>.unmodifiable(list));
    });
  }

  void moveHomeCardInList({
    required bool isDesktop,
    required List<HomeCardId> visibleOrder,
    required HomeCardId card,
    required int delta,
  }) {
    final idx = visibleOrder.indexOf(card);
    final nextIdx = idx + delta;
    if (idx < 0 || nextIdx < 0 || nextIdx >= visibleOrder.length) return;
    reorderHomeCards(
      isDesktop: isDesktop,
      dragged: card,
      target: visibleOrder[nextIdx],
    );
  }

  void setHomeCardSpan({
    required bool isDesktop,
    required HomeCardId card,
    required HomeCardSpan span,
  }) {
    _updateHomeLayout(isDesktop, (cur) {
      if (cur.spanOf(card) == span) return cur;
      final nextSpans = Map<HomeCardId, HomeCardSpan>.from(cur.spans);
      nextSpans[card] = span;
      return cur.copyWith(spans: Map<HomeCardId, HomeCardSpan>.unmodifiable(nextSpans));
    });
  }

  void setHomeCardHidden({
    required bool isDesktop,
    required HomeCardId card,
    required bool hidden,
  }) {
    _updateHomeLayout(isDesktop, (cur) {
      final nextHidden = Set<HomeCardId>.from(cur.hidden);
      if (hidden) {
        if (cur.order.length - nextHidden.length <= 1) return cur;
        nextHidden.add(card);
      } else {
        nextHidden.remove(card);
      }
      return cur.copyWith(hidden: Set<HomeCardId>.unmodifiable(nextHidden));
    });
  }

  void resetHomeLayout({required bool isDesktop}) {
    _updateHomeLayout(
      isDesktop,
      (_) => isDesktop ? kDefaultDesktopHomeLayout : kDefaultMobileHomeLayout,
    );
  }
}
