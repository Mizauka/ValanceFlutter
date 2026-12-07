import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../i18n/i18n.dart';
import '../services/platform_bridge.dart';
import 'app_scope.dart';

/// Native scheduler for weekly medication-plan reminders.
///
/// Once a minute (including while resident in the Windows system tray), plans
/// whose enabled reminder has a slot matching today's weekday inside a
/// 15-minute catch-up window are announced through native platform
/// notifications, falling back to an in-app toast if unavailable.
class ReminderService {
  ReminderService(this.controller);

  static const String _storageKey = 'valence-notified-slots-v2';
  static const Duration _checkInterval = Duration(minutes: 1);
  static const Duration _syncDebounce = Duration(milliseconds: 300);

  final ValenceAppController controller;
  Timer? _timer;
  Timer? _syncDebounceTimer;
  SharedPreferences? _prefs;
  bool _checking = false;
  bool _listening = false;
  String? _lastSyncedSignature;

  void start() {
    _timer?.cancel();
    if (!_listening) {
      _listening = true;
      controller.engine.plansRevisionListenable.addListener(_onScheduleChanged);
      controller.locale.addListener(_onScheduleChanged);
    }
    unawaited(_loadPrefsAndCheck());
    unawaited(syncNativeSchedule());
    _timer = Timer.periodic(_checkInterval, (_) => unawaited(checkDue()));
  }

  void dispose() {
    if (_listening) {
      _listening = false;
      controller.engine.plansRevisionListenable.removeListener(
        _onScheduleChanged,
      );
      controller.locale.removeListener(_onScheduleChanged);
    }
    _syncDebounceTimer?.cancel();
    _syncDebounceTimer = null;
    _timer?.cancel();
    _timer = null;
  }

  void _onScheduleChanged() {
    _syncDebounceTimer?.cancel();
    _syncDebounceTimer = Timer(_syncDebounce, () {
      _syncDebounceTimer = null;
      unawaited(syncNativeSchedule());
    });
  }

  Future<void> syncNativeSchedule({bool force = false}) async {
    final bridge = PlatformBridge.instance;
    if (!bridge.supportsScheduledReminders) return;
    final plans = controller.engine.plans;
    final locale = controller.locale.locale;
    final tr = controller.messages.settings.toasts;
    final payloads = <ScheduledReminderPayload>[];
    final sigParts = <String>[locale.name];
    for (final plan in plans) {
      if (!plan.reminderEnabled || !plan.isConfigured) continue;
      final title = tr.reminderNotifTitle(
        plan.name.isEmpty ? tr.defaultPlanName : plan.name,
      );
      final weekdays = plan.weekdays.isEmpty
          ? const <int>[1, 2, 3, 4, 5, 6, 7]
          : plan.weekdays;
      for (final weekday in weekdays) {
        if (weekday < 1 || weekday > 7) continue;
        for (final slot in plan.slotsForWeekday(weekday)) {
          final mins = slot.minutesFromMidnight;
          final hour = (mins ~/ 60).clamp(0, 23);
          final minute = (mins % 60).clamp(0, 59);
          final body = _slotBody(plan, slot, locale);
          final id = '${plan.id}-$weekday-${slot.id}';
          payloads.add(
            ScheduledReminderPayload(
              id: id,
              title: title,
              body: body,
              weekday: weekday,
              hour: hour,
              minute: minute,
            ),
          );
          sigParts.add('$id|$title|$body|$weekday|$hour:$minute');
        }
      }
    }
    final signature = sigParts.join('\n');
    if (!force && signature == _lastSyncedSignature) return;
    _lastSyncedSignature = signature;
    await bridge.syncScheduledReminders(payloads);
  }

  Future<void> _loadPrefsAndCheck() async {
    _prefs ??= await SharedPreferences.getInstance();
    await checkDue();
  }

  Map<String, int> _loadSlots(DateTime referenceNow) {
    try {
      final raw = _prefs?.getString(_storageKey);
      if (raw == null || raw.isEmpty) return {};
      final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final cutoff = referenceNow.millisecondsSinceEpoch - 7 * 86400000;
      final clean = <String, int>{};
      parsed.forEach((key, value) {
        final ts = value is num ? value.toInt() : int.tryParse('$value');
        if (ts != null && ts >= cutoff) clean[key] = ts;
      });
      return clean;
    } on Object catch (e) {
      debugPrint('ReminderService._loadSlots failed: $e');
      return {};
    }
  }

  Future<void> _persistSlots(Map<String, int> slots) async {
    try {
      await _prefs?.setString(_storageKey, jsonEncode(slots));
    } on Object catch (e) {
      debugPrint('ReminderService._persistSlots failed: $e');
    }
  }

  String _slotBody(Plan plan, PlanScheduleSlot slot, VlLocale locale) {
    final matched = controller.engine.getDrug(plan.drugId);
    final drugLabel = matched != null
        ? getDrugPrimaryName(matched, locale)
        : (plan.drugName.isNotEmpty ? plan.drugName : plan.drugId);
    final routeLabel = getLocalizedRouteLabel(plan.routeForSlot(slot), locale);
    return '${slot.time} · $drugLabel ${formatDoseAmount(slot.doseAmount)}${plan.doseUnitForSlot(slot)} ($routeLabel)';
  }

  Future<void> checkDue({@visibleForTesting DateTime? now}) async {
    if (_checking) return;
    _checking = true;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final plans = controller.engine.plans;
      if (plans.isEmpty) return;
      final current = now ?? DateTime.now();
      final minutes = current.hour * 60 + current.minute;
      final dateKey =
          '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
      final notified = _loadSlots(current);
      var notifiedDirty = false;
      final msg = controller.messages;
      final locale = controller.locale.locale;
      final tr = msg.settings.toasts;

      try {
        for (final plan in plans) {
          if (!plan.reminderEnabled || !plan.isConfigured) continue;
          final todaySlots = plan.slotsForWeekday(current.weekday);
          for (final slot in todaySlots) {
            final delta = minutes - slot.minutesFromMidnight;
            if (delta < 0 || delta > 15) continue;
            final slotKey = '${plan.id}:$dateKey:${slot.id}:${slot.time}';
            if (notified.containsKey(slotKey)) continue;
            notified[slotKey] = current.millisecondsSinceEpoch;
            notifiedDirty = true;

            final title = tr.reminderNotifTitle(
              plan.name.isEmpty ? tr.defaultPlanName : plan.name,
            );
            final body = _slotBody(plan, slot, locale);
            final sent = await PlatformBridge.instance.showNotification(
              title: title,
              body: body,
              tag: 'valence-plan-${plan.id}-${slot.id}',
            );
            if (!sent) {
              controller.toast.show('$title: $body', tone: VlToastTone.info);
            }
          }
        }
      } finally {
        if (notifiedDirty) {
          await _persistSlots(notified);
        }
      }
    } finally {
      _checking = false;
    }
  }
}
