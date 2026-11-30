import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  }) =>
      HrtTargetBands(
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

HrtTargetZone evaluateHrtTargetZone(double valueInTargetUnit, HrtTargetBands b) {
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
  bool _minimizeToTray = true;
  HrtTargetMode _mode = HrtTargetMode.none;
  HrtTargetBands _feminizing = kDefaultFeminizingBands;
  HrtTargetBands _masculinizing = kDefaultMasculinizingBands;
  SharedPreferences? _prefs;

  bool get disclaimerAccepted => _disclaimerAccepted;
  bool get journalDisclaimerAccepted => _journalDisclaimerAccepted;
  bool get showJournalDrugs => _showJournalDrugs;
  bool get minimizeToTray => _minimizeToTray;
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
    if (raw == null || raw.isEmpty) return;
    try {
      final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _disclaimerAccepted = parsed['disclaimerAccepted'] == true;
      _journalDisclaimerAccepted = parsed['journalDisclaimerAccepted'] == true;
      _showJournalDrugs = parsed['showJournalDrugs'] == true;
      if (parsed.containsKey('minimizeToTray')) {
        _minimizeToTray = parsed['minimizeToTray'] == true;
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
          'minimizeToTray': _minimizeToTray,
          'hrtTarget': {
            'mode': _mode.id,
            'feminizing': _feminizing.toJson(),
            'masculinizing': _masculinizing.toJson(),
          },
        }),
      );
    } catch (_) {}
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
    if (_showJournalDrugs == enabled) return;
    _showJournalDrugs = enabled;
    notifyListeners();
    _persist();
  }

  void setMinimizeToTray(bool enabled) {
    if (_minimizeToTray == enabled) return;
    _minimizeToTray = enabled;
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
