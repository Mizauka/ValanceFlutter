import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/types.dart' show JournalGroup;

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

class AppPreferencesStore extends ChangeNotifier {
  static const String storageKey = 'valence-app-preferences-v1';

  bool _disclaimerAccepted = false;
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
  SharedPreferences? _prefs;

  bool get disclaimerAccepted => _disclaimerAccepted;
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

  Future<void> init([SharedPreferences? prefs]) async {
    _prefs = prefs ?? await SharedPreferences.getInstance();
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      // First launch: make the everyday psychoactive category available.
      _enabledJournalGroups.add(JournalGroup.common);
      _acceptedJournalGroups.add(JournalGroup.common);
      _showJournalDrugs = true;
      return;
    }
    try {
      final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _disclaimerAccepted = parsed['disclaimerAccepted'] == true;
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
      notifyListeners();
    } catch (_) {
      // Ignore corrupt preferences
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString(
        storageKey,
        jsonEncode({
          'disclaimerAccepted': _disclaimerAccepted,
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
        }),
      );
    } catch (_) {}
  }

  void setFontScalePreference(VlFontScalePreference value) {
    if (_fontScale == value) return;
    _fontScale = value;
    notifyListeners();
    _persist();
  }

  void acceptDisclaimer() {
    if (_disclaimerAccepted) return;
    _disclaimerAccepted = true;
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
}
