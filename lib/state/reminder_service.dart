import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:valance_ui/valance_ui.dart';

import '../engine/index.dart';
import '../i18n/i18n.dart';
import '../services/platform_bridge.dart';
import 'app_scope.dart';

/// Foreground scheduler for medication-plan reminders.
///
/// Mirrors the Vue PWA's due-slot check: once a minute, plans whose enabled
/// reminder falls inside a 15-minute catch-up window are announced through the
/// browser Notification API when available, otherwise through an in-app toast.
class ReminderService {
  ReminderService(this.controller);

  static const String _storageKey = 'valence-notified-slots-v1';
  static const Duration _checkInterval = Duration(minutes: 1);

  final ValenceAppController controller;
  Timer? _timer;
  SharedPreferences? _prefs;
  bool _checking = false;

  void start() {
    _timer?.cancel();
    unawaited(_loadPrefsAndCheck());
    _timer = Timer.periodic(_checkInterval, (_) => unawaited(checkDue()));
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _loadPrefsAndCheck() async {
    _prefs ??= await SharedPreferences.getInstance();
    await checkDue();
  }

  Map<String, int> _loadSlots() {
    try {
      final raw = _prefs?.getString(_storageKey);
      if (raw == null || raw.isEmpty) return {};
      final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final cutoff = DateTime.now().millisecondsSinceEpoch - 7 * 86400000;
      final clean = <String, int>{};
      parsed.forEach((key, value) {
        final ts = value is num ? value.toInt() : int.tryParse('$value');
        if (ts != null && ts >= cutoff) clean[key] = ts;
      });
      return clean;
    } catch (_) {
      return {};
    }
  }

  void _saveSlot(String key) {
    try {
      final slots = _loadSlots()..[key] = DateTime.now().millisecondsSinceEpoch;
      unawaited(_prefs?.setString(_storageKey, jsonEncode(slots)));
    } catch (_) {}
  }

  bool _isDueToday(Plan plan, DateTime now) {
    final interval = (plan.reminder?.intervalDays ?? 1).clamp(1, 3650);
    if (interval <= 1) return true;
    final created = DateTime.tryParse(plan.createdAt) ?? now;
    final base = DateTime(created.year, created.month, created.day);
    final today = DateTime(now.year, now.month, now.day);
    final days = today.difference(base).inDays;
    return days >= 0 && days % interval == 0;
  }

  String _body(Plan plan, TvpMessages msg, VlLocale locale) {
    final tr = msg.settings.toasts;
    if (plan.doses.isEmpty) return tr.planDue(plan.name);
    final summary = plan.doses
        .take(3)
        .map(
          (d) =>
              '${d.drugName} ${formatDoseAmount(d.doseAmount)}${d.doseUnit} '
              '(${getLocalizedRouteLabel(d.route, locale)})',
        )
        .join(' · ');
    return plan.doses.length > 3
        ? tr.planSummaryMore(summary, plan.doses.length)
        : summary;
  }

  Future<void> checkDue() async {
    if (_checking) return;
    _checking = true;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final plans = controller.engine.plans;
      if (plans.isEmpty) return;
      final now = DateTime.now();
      final minutes = now.hour * 60 + now.minute;
      final dateKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final slots = _loadSlots();
      final msg = controller.messages;
      final locale = controller.locale.locale;
      final tr = msg.settings.toasts;

      for (final plan in plans) {
        final reminder = plan.reminder;
        if (reminder == null || !reminder.enabled || reminder.time.isEmpty) {
          continue;
        }
        if (!_isDueToday(plan, now)) continue;
        final parts = reminder.time.split(':');
        final hh = int.tryParse(parts.first);
        final mm = parts.length > 1 ? int.tryParse(parts[1]) : 0;
        if (hh == null || mm == null) continue;
        final delta = minutes - (hh * 60 + mm);
        if (delta < 0 || delta > 15) continue;
        final slotKey = '${plan.id}:$dateKey:${reminder.time}';
        if (slots.containsKey(slotKey)) continue;
        _saveSlot(slotKey);

        final title = tr.reminderNotifTitle(
          plan.name.isEmpty ? tr.defaultPlanName : plan.name,
        );
        final body = _body(plan, msg, locale);
        final sent = await PlatformBridge.instance.showNotification(
          title: title,
          body: body,
          tag: 'valence-plan-${plan.id}',
        );
        if (!sent) {
          controller.toast.show(
            '$title: $body',
            tone: VlToastTone.info,
          );
        }
      }
    } finally {
      _checking = false;
    }
  }
}
