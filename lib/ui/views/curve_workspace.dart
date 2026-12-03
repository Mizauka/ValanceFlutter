import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_preferences_store.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/engine_store.dart';
import '../../state/substance_colors_store.dart';
import '../../state/workbench_store.dart';
import '../charts/valence_effect_chart.dart';
import '../charts/valence_pk_chart.dart';
import '../widgets/dose_day_timeline_block.dart';
import '../widgets/emergency_help_sheet.dart';
import '../widgets/flat_ui.dart';
import '../widgets/home_stats_cards.dart';

/// Responsive breakpoint tiers dedicated to the Curve / Home dashboard tab:
/// - [compact]: `< 640px` (phone or very narrow split — 1 chart column)
/// - [medium]: `640px – 1059px` (2-column desktop/tablet — 2 charts side-by-side)
/// - [wide]: `>= 1060px` (6-unit wide desktop — supports 1/3, 1/2, 2/3, full)
enum _CurveGridBreakpoint { compact, medium, wide }

class CurveWorkspace extends StatelessWidget {
  const CurveWorkspace({super.key, this.isDesktopSurface = false});

  /// True when hosted inside the desktop/tablet workspace tab so desktop &
  /// mobile layouts persist independently with their own defaults.
  final bool isDesktopSurface;

  static _CurveGridBreakpoint _breakpointForWidth(double width) {
    if (width >= 1060.0) return _CurveGridBreakpoint.wide;
    if (width >= 640.0) return _CurveGridBreakpoint.medium;
    return _CurveGridBreakpoint.compact;
  }

  static bool _isChartCard(HomeCardId id) =>
      id == HomeCardId.pk ||
      id == HomeCardId.subjectiveEffect ||
      id == HomeCardId.targetOccupancy;

  static int _totalCols(_CurveGridBreakpoint bp) =>
      bp == _CurveGridBreakpoint.wide ? 6 : 2;

  static int _resolveColSpan(
    HomeCardId id,
    HomeCardSpan span,
    _CurveGridBreakpoint bp,
  ) {
    switch (bp) {
      case _CurveGridBreakpoint.compact:
        if (_isChartCard(id) || id == HomeCardId.todayDoses) return 2;
        return (span == HomeCardSpan.half || span == HomeCardSpan.third)
            ? 1
            : 2;
      case _CurveGridBreakpoint.medium:
        return (span == HomeCardSpan.third || span == HomeCardSpan.half)
            ? 1
            : 2;
      case _CurveGridBreakpoint.wide:
        return switch (span) {
          HomeCardSpan.third => 2,
          HomeCardSpan.half => 3,
          HomeCardSpan.wide => 4,
          HomeCardSpan.full => 6,
        };
    }
  }

  static bool _canResizeCard(HomeCardId id, _CurveGridBreakpoint bp) {
    if (bp == _CurveGridBreakpoint.compact) {
      return id == HomeCardId.usageStats || id == HomeCardId.tolerancePreview;
    }
    return true;
  }

  static HomeCardSpan _nextSpan(HomeCardSpan current, _CurveGridBreakpoint bp) {
    if (bp == _CurveGridBreakpoint.wide) {
      return switch (current) {
        HomeCardSpan.third => HomeCardSpan.half,
        HomeCardSpan.half => HomeCardSpan.wide,
        HomeCardSpan.wide => HomeCardSpan.full,
        HomeCardSpan.full => HomeCardSpan.third,
      };
    }
    return (current == HomeCardSpan.third || current == HomeCardSpan.half)
        ? HomeCardSpan.full
        : HomeCardSpan.half;
  }

  static String _spanLabel(
    HomeCardSpan span,
    _CurveGridBreakpoint bp,
    VlLocale loc,
  ) {
    if (bp == _CurveGridBreakpoint.wide) {
      return switch (span) {
        HomeCardSpan.third => '1/3',
        HomeCardSpan.half => '1/2',
        HomeCardSpan.wide => '2/3',
        HomeCardSpan.full => switch (loc) {
          VlLocale.en => 'Full',
          VlLocale.zhTW => '全寬',
          VlLocale.ja => '全幅',
          VlLocale.zhCN => '全宽',
        },
      };
    }
    final isHalf = span == HomeCardSpan.third || span == HomeCardSpan.half;
    if (isHalf) {
      return switch (loc) {
        VlLocale.en => '1/2',
        VlLocale.zhTW => '半寬',
        VlLocale.ja => '半幅',
        VlLocale.zhCN => '半宽',
      };
    }
    return switch (loc) {
      VlLocale.en => 'Full',
      VlLocale.zhTW => '全寬',
      VlLocale.ja => '全幅',
      VlLocale.zhCN => '全宽',
    };
  }

  static String _cardTitle(HomeCardId id, VlLocale loc) => switch ((id, loc)) {
    (HomeCardId.pk, VlLocale.en) => 'Blood Concentration',
    (HomeCardId.pk, VlLocale.zhTW) => '血藥濃度',
    (HomeCardId.pk, VlLocale.ja) => '血中濃度',
    (HomeCardId.pk, VlLocale.zhCN) => '血药浓度',
    (HomeCardId.subjectiveEffect, VlLocale.en) => 'Subjective Effect',
    (HomeCardId.subjectiveEffect, VlLocale.zhTW) => '主觀藥效',
    (HomeCardId.subjectiveEffect, VlLocale.ja) => '主観薬効',
    (HomeCardId.subjectiveEffect, VlLocale.zhCN) => '主观药效',
    (HomeCardId.targetOccupancy, VlLocale.en) => 'Target Occupancy',
    (HomeCardId.targetOccupancy, VlLocale.zhTW) => '靶點佔有率',
    (HomeCardId.targetOccupancy, VlLocale.ja) => '標的占有率',
    (HomeCardId.targetOccupancy, VlLocale.zhCN) => '靶点占有率',
    (HomeCardId.todayDoses, VlLocale.en) => "Today's Doses",
    (HomeCardId.todayDoses, VlLocale.zhTW) => '當日用藥',
    (HomeCardId.todayDoses, VlLocale.ja) => '本日の服用',
    (HomeCardId.todayDoses, VlLocale.zhCN) => '当日用药',
    (HomeCardId.usageStats, VlLocale.en) => 'Substance Usage',
    (HomeCardId.usageStats, VlLocale.zhTW) => '物質使用分佈',
    (HomeCardId.usageStats, VlLocale.ja) => '物質使用分布',
    (HomeCardId.usageStats, VlLocale.zhCN) => '物质使用分布',
    (HomeCardId.tolerancePreview, VlLocale.en) => 'Tolerance',
    (HomeCardId.tolerancePreview, VlLocale.zhTW) => '耐受性預測',
    (HomeCardId.tolerancePreview, VlLocale.ja) => '耐性予測',
    (HomeCardId.tolerancePreview, VlLocale.zhCN) => '耐受性预测',
  };

  static String _breakpointLabel(_CurveGridBreakpoint bp, VlLocale loc) =>
      switch ((bp, loc)) {
        (_CurveGridBreakpoint.compact, VlLocale.en) => '1-Col',
        (_CurveGridBreakpoint.compact, VlLocale.zhTW) => '單欄',
        (_CurveGridBreakpoint.compact, VlLocale.ja) => '1列',
        (_CurveGridBreakpoint.compact, VlLocale.zhCN) => '单栏',
        (_CurveGridBreakpoint.medium, VlLocale.en) => '2-Col',
        (_CurveGridBreakpoint.medium, VlLocale.zhTW) => '雙欄',
        (_CurveGridBreakpoint.medium, VlLocale.ja) => '2列',
        (_CurveGridBreakpoint.medium, VlLocale.zhCN) => '双栏',
        (_CurveGridBreakpoint.wide, VlLocale.en) => '3-Col',
        (_CurveGridBreakpoint.wide, VlLocale.zhTW) => '三欄',
        (_CurveGridBreakpoint.wide, VlLocale.ja) => '3列',
        (_CurveGridBreakpoint.wide, VlLocale.zhCN) => '三栏',
      };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.engine,
        ctrl.colors,
        ctrl.prefs,
        ctrl.locale,
        ctrl.workbench,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final loc = ctrl.locale.locale;
        final editing = ctrl.workbench.homeLayoutEditing;
        final layout = ctrl.prefs.homeLayoutFor(isDesktop: isDesktopSurface);
        final applyTolerance = ctrl.prefs.toleranceAttenuationEnabled;
        final allEffSummaries = ctrl.engine.effectSummaries;
        final acuteSummaries = [
          for (final s in allEffSummaries)
            if (s.pdMode != PdMode.occupancy) s,
        ];
        final occupancySummaries = [
          for (final s in allEffSummaries)
            if (s.pdMode == PdMode.occupancy) s,
        ];
        final showSubjective =
            ctrl.prefs.showEffectCurve && acuteSummaries.isNotEmpty;
        final showOccupancy =
            ctrl.prefs.showEffectCurve && occupancySummaries.isNotEmpty;
        final showPk =
            (!showSubjective && !showOccupancy) ||
            ctrl.engine.rawResults.isNotEmpty;
        final hasTolerance = hasActiveHomeTolerance(ctrl);
        final allDrugs = ctrl.engine.allDrugs;

        final pkTiles = [
          for (final s in ctrl.engine.summaries)
            () {
              DrugRecord? matched;
              for (final d in allDrugs) {
                if ((s.groupId.isNotEmpty &&
                        (d.groupId == s.groupId || d.drugId == s.groupId)) ||
                    d.name == s.name ||
                    (s.zhName != null && d.zhName == s.zhName) ||
                    d.groupId == s.name) {
                  matched = d;
                  break;
                }
              }
              final colorKey = resolveSubstanceColorKey(
                groupId: s.groupId,
                name: s.name,
              );
              return (
                key: s.name,
                color: ctrl.colors.getSubstanceFlutterColor(colorKey),
                name: matched != null
                    ? getDrugPrimaryName(matched, loc)
                    : getDrugPrimaryNameFromParts(
                        name: s.name,
                        zhName: s.zhName,
                        locale: loc,
                      ),
                badgeLabel: s.hasCalibration ? msg.curve.calibratedBadge : null,
                badgePrimaryTone: false,
                currentText: formatConcentration(
                  s.calibratedCurrent ?? s.current,
                  s.unit,
                ),
                peakText: formatConcentration(
                  s.calibratedPeak ?? s.peak,
                  s.unit,
                ),
                peakTime: formatCompactDateTimeFromHours(s.peakTimeH),
                severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
              );
            }(),
        ];

        ({
          String drugId,
          Color color,
          String name,
          EffectPhase phase,
          String badgeLabel,
          bool badgePrimaryTone,
          String? secondaryBadgeLabel,
          int currentPct,
          String subText,
          DoseSeverityInfo? severity,
        })
        buildEffectTile(EffectSummary s) {
          final matched = ctrl.engine.getDrug(s.drugId);
          final colorKey = resolveSubstanceColorKey(
            groupId: matched?.groupId,
            drugId: s.drugId,
            name: s.name,
          );
          final curIntensity = applyTolerance
              ? s.currentIntensity
              : (s.rawCurrentIntensity ?? s.currentIntensity);
          String badgeLabel;
          bool badgePrimaryTone;
          String? secondaryBadgeLabel;
          if (s.pdMode == PdMode.occupancy &&
              s.phase != EffectPhase.over &&
              s.phase != EffectPhase.upcoming) {
            final zone = evaluateMaintenanceEffectZone(
              curIntensity,
              low: s.therapeuticLow ?? kSertTherapeuticLow,
              high: s.therapeuticHigh ?? kSertTherapeuticHigh,
            );
            badgePrimaryTone = zone == TherapeuticZoneStatus.above;
            badgeLabel = switch ((zone, loc)) {
              (TherapeuticZoneStatus.inRange, VlLocale.en) => 'In Window',
              (TherapeuticZoneStatus.inRange, VlLocale.zhTW) => '治療窗內',
              (TherapeuticZoneStatus.inRange, VlLocale.ja) => '治療域内',
              (TherapeuticZoneStatus.inRange, VlLocale.zhCN) => '治疗窗内',
              (TherapeuticZoneStatus.below, VlLocale.en) => 'Below Window',
              (TherapeuticZoneStatus.below, VlLocale.zhTW) => '低於治療窗',
              (TherapeuticZoneStatus.below, VlLocale.ja) => '治療域未満',
              (TherapeuticZoneStatus.below, VlLocale.zhCN) => '低于治疗窗',
              (TherapeuticZoneStatus.above, VlLocale.en) => 'Above Window',
              (TherapeuticZoneStatus.above, VlLocale.zhTW) => '高於治療窗',
              (TherapeuticZoneStatus.above, VlLocale.ja) => '治療域超過',
              (TherapeuticZoneStatus.above, VlLocale.zhCN) => '高于治疗窗',
            };
            if (s.currentSecondaryOccupancy != null &&
                s.currentSecondaryOccupancy! >= kNetActivationThreshold) {
              secondaryBadgeLabel =
                  'NE ${(s.currentSecondaryOccupancy! * 100).round()}%';
            }
          } else if (s.cautionLevel != null &&
              curIntensity >= s.cautionLevel!) {
            badgePrimaryTone = true;
            badgeLabel = switch (loc) {
              VlLocale.en => 'High Risk',
              VlLocale.zhTW => '過度鎮靜',
              VlLocale.ja => '過鎮静警戒',
              VlLocale.zhCN => '过度镇静',
            };
          } else {
            badgeLabel = getLocalizedEffectPhaseLabel(s.phase, loc);
            badgePrimaryTone = s.phase == EffectPhase.peak;
          }
          final peakPct =
              ((applyTolerance
                          ? s.peakIntensity
                          : (s.rawPeakIntensity ?? s.peakIntensity)) *
                      100)
                  .round();
          final peakTime = formatCompactDateTimeFromHours(s.peakTimeH);
          final overTime = formatCompactDateTimeFromHours(s.overTimeH);
          final showOnsetProgress =
              s.pdMode == PdMode.occupancy &&
              s.currentClinicalOnset != null &&
              curIntensity > 0.05 &&
              (curIntensity - s.currentClinicalOnset!) >= 0.06;
          final subText = showOnsetProgress
              ? switch (loc) {
                  VlLocale.en =>
                    'Peak $peakPct% ($peakTime) · Steady ${(s.currentClinicalOnset! * 100).round()}%',
                  VlLocale.zhTW =>
                    '峰值 $peakPct% ($peakTime) · 穩態起效 ${(s.currentClinicalOnset! * 100).round()}%',
                  VlLocale.ja =>
                    'ピーク $peakPct% ($peakTime) · 定常 ${(s.currentClinicalOnset! * 100).round()}%',
                  VlLocale.zhCN =>
                    '峰值 $peakPct% ($peakTime) · 稳态起效 ${(s.currentClinicalOnset! * 100).round()}%',
                }
              : msg.curve.effectPeakText(peakPct, peakTime, overTime);
          return (
            drugId: s.drugId,
            color: ctrl.colors.getSubstanceFlutterColor(colorKey),
            name: getDrugPrimaryNameFromParts(
              drugId: s.drugId,
              name: s.name,
              zhName: s.zhName,
              locale: loc,
            ),
            phase: s.phase,
            badgeLabel: badgeLabel,
            badgePrimaryTone: badgePrimaryTone,
            secondaryBadgeLabel: secondaryBadgeLabel,
            currentPct: (curIntensity * 100).round(),
            subText: subText,
            severity: buildDoseSeverityBadge(drug: matched, ctrl: ctrl),
          );
        }

        final acuteTiles = [for (final s in acuteSummaries) buildEffectTile(s)];
        final occupancyTiles = [
          for (final s in occupancySummaries) buildEffectTile(s),
        ];

        final occupancyTargets = <String>[];
        if (occupancySummaries.any((s) => s.targetGroup == PdTargetGroup.sert)) {
          occupancyTargets.add('SERT');
        }
        if (occupancySummaries.any(
          (s) =>
              s.currentSecondaryOccupancy != null &&
              s.currentSecondaryOccupancy! >= 0.15,
        )) {
          occupancyTargets.add('NET');
        }
        if (occupancySummaries.any((s) => s.targetGroup == PdTargetGroup.d2)) {
          occupancyTargets.add('D2');
        }
        final firstOcc = occupancySummaries.isNotEmpty
            ? occupancySummaries.first
            : null;
        final occWindowMeta =
            (firstOcc?.therapeuticLow != null &&
                firstOcc?.therapeuticHigh != null)
            ? '${(firstOcc!.therapeuticLow! * 100).round()}%–${(firstOcc.therapeuticHigh! * 100).round()}%'
            : '';
        final occupancyHeaderMeta = [
          if (occupancyTargets.isNotEmpty) occupancyTargets.join(' / '),
          if (occWindowMeta.isNotEmpty) occWindowMeta,
        ].join(' · ');

        final now = DateTime.now();
        final todayDoses = ctrl.engine.doses.where((d) {
          final dt = DateTime.fromMillisecondsSinceEpoch(
            (d.timestamp * 1000.0).round(),
          );
          return dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day;
        }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        final topRecent = todayDoses;
        final activeDdi = ctrl.engine.activeDdiWarnings;

        bool hasDataForCard(HomeCardId id) => switch (id) {
          HomeCardId.pk => showPk,
          HomeCardId.subjectiveEffect => showSubjective,
          HomeCardId.targetOccupancy => showOccupancy,
          HomeCardId.todayDoses => topRecent.isNotEmpty,
          HomeCardId.usageStats => true,
          HomeCardId.tolerancePreview => hasTolerance,
        };

        Widget buildPlaceholderCard(HomeCardId id) {
          final t = context.vl;
          final scale = context.vlScale;
          final emptyHint = switch (loc) {
            VlLocale.en => 'No active data yet · appears automatically',
            VlLocale.zhTW => '暫無資料 · 記錄對應藥物後自動顯示',
            VlLocale.ja => 'データなし · 記録すると自動で表示されます',
            VlLocale.zhCN => '暂无数据 · 记录对应药物后自动显示',
          };
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
            color: t.bgSurface,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VlIcon('layout', size: 18, color: t.textMuted),
                const SizedBox(height: 6),
                Text(
                  _cardTitle(id, loc),
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontSm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  emptyHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                ),
              ],
            ),
          );
        }

        final pkHeaderMeta = pkTiles.isEmpty
            ? 'PK'
            : switch (loc) {
                VlLocale.en => 'PK · ${pkTiles.length}',
                VlLocale.zhTW => 'PK · ${pkTiles.length} 種',
                VlLocale.ja => 'PK · ${pkTiles.length} 種',
                VlLocale.zhCN => 'PK · ${pkTiles.length} 种',
              };
        const subjectiveHeaderMeta = 'PD · 0%–100%';
        final usageHeaderMeta = switch (loc) {
          VlLocale.en => '30d',
          VlLocale.zhTW => '近 30 天',
          VlLocale.ja => '過去 30 日',
          VlLocale.zhCN => '近 30 天',
        };
        final toleranceHeaderMeta = switch (loc) {
          VlLocale.en => '60d',
          VlLocale.zhTW => '近 2 個月',
          VlLocale.ja => '過去 2 ヶ月',
          VlLocale.zhCN => '近 2 个月',
        };

        String? cardHeaderMeta(HomeCardId id) => switch (id) {
          HomeCardId.pk => pkHeaderMeta,
          HomeCardId.subjectiveEffect => subjectiveHeaderMeta,
          HomeCardId.targetOccupancy =>
            occupancyHeaderMeta.isNotEmpty ? occupancyHeaderMeta : null,
          HomeCardId.todayDoses =>
            topRecent.isNotEmpty ? msg.curve.recentCount(topRecent.length) : null,
          HomeCardId.usageStats => usageHeaderMeta,
          HomeCardId.tolerancePreview => toleranceHeaderMeta,
        };

        Widget wrapWithHeader(HomeCardId id, Widget body) {
          if (editing) return body;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              FlatSectionHeader(
                title: _cardTitle(id, loc),
                meta: cardHeaderMeta(id),
              ),
              const SizedBox(height: 6),
              body,
            ],
          );
        }

        Widget buildCardBody(HomeCardId id, {required bool compactChart}) {
          if (!hasDataForCard(id)) {
            return buildPlaceholderCard(id);
          }
          switch (id) {
            case HomeCardId.pk:
              return wrapWithHeader(
                id,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(
                      child: ValencePkChart(compactStage: compactChart),
                    ),
                    if (pkTiles.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      CurveKpiGrid(
                        children: [
                          for (final tile in pkTiles)
                            CurveKpiTileCard(
                              stripeColor: tile.color,
                              title: tile.name,
                              badgeLabel: tile.badgeLabel,
                              badgePrimaryTone: tile.badgePrimaryTone,
                              valueText: tile.currentText,
                              subText: msg.curve.peakText(
                                tile.peakText,
                                tile.peakTime,
                              ),
                              severity: tile.severity,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            case HomeCardId.subjectiveEffect:
              return wrapWithHeader(
                id,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(
                      child: ValenceEffectChart(
                        key: const ValueKey('home-subjective-effect-chart'),
                        kind: EffectChartKind.subjective,
                        compactStage: compactChart,
                      ),
                    ),
                    if (acuteTiles.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      CurveKpiGrid(
                        children: [
                          for (final tile in acuteTiles)
                            CurveKpiTileCard(
                              stripeColor: tile.color,
                              title: tile.name,
                              badgeLabel: tile.badgeLabel,
                              badgePrimaryTone: tile.badgePrimaryTone,
                              secondaryBadgeLabel: tile.secondaryBadgeLabel,
                              valueText: '${tile.currentPct}%',
                              subText: tile.subText,
                              severity: tile.severity,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            case HomeCardId.targetOccupancy:
              return wrapWithHeader(
                id,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(
                      child: ValenceEffectChart(
                        key: const ValueKey('home-target-occupancy-chart'),
                        kind: EffectChartKind.occupancy,
                        compactStage: compactChart,
                      ),
                    ),
                    if (occupancyTiles.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      CurveKpiGrid(
                        children: [
                          for (final tile in occupancyTiles)
                            CurveKpiTileCard(
                              stripeColor: tile.color,
                              title: tile.name,
                              badgeLabel: tile.badgeLabel,
                              badgePrimaryTone: tile.badgePrimaryTone,
                              secondaryBadgeLabel: tile.secondaryBadgeLabel,
                              valueText: '${tile.currentPct}%',
                              subText: tile.subText,
                              severity: tile.severity,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            case HomeCardId.todayDoses:
              final map = <String, List<DisplayDose>>{};
              for (final d in topRecent) {
                final date = formatDateGroup(d.timestamp);
                map.putIfAbsent(date, () => []).add(d);
              }
              final groups = map.entries.map((e) {
                final firstDt = DateTime.fromMillisecondsSinceEpoch(
                  (e.value.first.timestamp * 1000.0).round(),
                );
                return (
                  dateLabel: e.key,
                  dayDate: DateTime(firstDt.year, firstDt.month, firstDt.day),
                  doses: e.value,
                );
              }).toList();
              final editingDoseId = ctrl.workbench.editingDoseId;
              return wrapWithHeader(
                id,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var gi = 0; gi < groups.length; gi++)
                      DoseDayTimelineBlock(
                        dateLabel: groups[gi].dateLabel,
                        isFirstGroup: gi == 0,
                        isLastGroup: gi == groups.length - 1,
                        editTooltip: msg.tabs.editDose,
                        onOpenDayDetail: () => ctrl.workbench.openDayDetail(
                          groups[gi].dayDate,
                          loc,
                        ),
                        onEditDose: (d) =>
                            ctrl.workbench.openDoseInspector(d.doseId, loc),
                        entries: [
                          for (final d in groups[gi].doses)
                            () {
                              final matched = ctrl.engine.getDrug(d.drugId);
                              final colorKey = resolveSubstanceColorKey(
                                groupId: matched?.groupId,
                                drugId: d.drugId,
                                name: d.drugName,
                              );
                              return DoseDayTimelineEntry(
                                dose: d,
                                timeText: formatTimeHM(d.timestamp),
                                dotColor: ctrl.colors.getSubstanceFlutterColor(
                                  colorKey,
                                ),
                                title: resolveDisplayDrugName(
                                  d.drugId,
                                  d.drugName,
                                  allDrugs,
                                  loc,
                                ),
                                subtitle:
                                    '${formatDoseAmount(d.displayAmount)} ${d.displayUnit} · ${getLocalizedRouteLabel(d.routeOfAdministration, loc)}',
                                isEditing:
                                    ctrl.workbench.mobileSheet?.kind ==
                                        MobileSheetKind.editDose &&
                                    editingDoseId == d.doseId,
                              );
                            }(),
                        ],
                      ),
                  ],
                ),
              );
            case HomeCardId.usageStats:
              return wrapWithHeader(
                id,
                const RepaintBoundary(
                  child: HomeMonthlyUsageCard(showEyebrow: false),
                ),
              );
            case HomeCardId.tolerancePreview:
              return wrapWithHeader(
                id,
                const RepaintBoundary(
                  child: HomeTolerancePreviewCard(showEyebrow: false),
                ),
              );
          }
        }

        final visibleCards = <HomeCardId>[
          for (final id in layout.order)
            if (!layout.isHidden(id) && (editing || hasDataForCard(id))) id,
        ];
        final hiddenCards = <HomeCardId>[
          for (final id in layout.order)
            if (layout.isHidden(id)) id,
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final availW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 600.0;
            final bp = _breakpointForWidth(availW);
            final totalCols = _totalCols(bp);
            final isMultiCol = bp != _CurveGridBreakpoint.compact;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (activeDdi.isNotEmpty) ...[
                  ActiveDdiAlertPanel(
                    warnings: activeDdi,
                    allDrugs: allDrugs,
                    loc: loc,
                    msg: msg,
                  ),
                  const SizedBox(height: 10),
                ],
                if (editing) ...[
                  _HomeLayoutEditBar(
                    loc: loc,
                    breakpointLabel: _breakpointLabel(bp, loc),
                    hiddenCards: hiddenCards,
                    cardTitle: (id) => _cardTitle(id, loc),
                    onAddCard: (id) => ctrl.prefs.setHomeCardHidden(
                      isDesktop: isDesktopSurface,
                      card: id,
                      hidden: false,
                    ),
                    onReset: () =>
                        ctrl.prefs.resetHomeLayout(isDesktop: isDesktopSurface),
                    onDone: () => ctrl.workbench.setHomeLayoutEditing(false),
                  ),
                  const SizedBox(height: 12),
                ],
                if (visibleCards.isNotEmpty)
                  _MasonrySpanGrid(
                    totalCols: totalCols,
                    mainAxisSpacing: 12.0,
                    crossAxisSpacing: 12.0,
                    children: [
                      for (var visIdx = 0; visIdx < visibleCards.length; visIdx++)
                        () {
                          final id = visibleCards[visIdx];
                          var spanCols = _resolveColSpan(
                            id,
                            layout.spanOf(id),
                            bp,
                          );
                          if (visibleCards.length == 1 && !editing) {
                            spanCols = totalCols;
                          }
                          return _MasonrySpanItem(
                            key: ValueKey('home-masonry-${id.id}'),
                            colSpan: spanCols,
                            child: _EditableDashboardTile(
                              key: ValueKey('home-card-${id.id}'),
                              id: id,
                              title: _cardTitle(id, loc),
                              subtitle: cardHeaderMeta(id),
                              editing: editing,
                              isDesktopDrag: isDesktopSurface,
                              isMultiCol: isMultiCol,
                              canMovePrev: visIdx > 0,
                              canMoveNext: visIdx < visibleCards.length - 1,
                              canResize: _canResizeCard(id, bp),
                              canHide: visibleCards.length > 1,
                              spanLabel: _spanLabel(layout.spanOf(id), bp, loc),
                              onMovePrev: () => ctrl.prefs.moveHomeCardInList(
                                isDesktop: isDesktopSurface,
                                visibleOrder: visibleCards,
                                card: id,
                                delta: -1,
                              ),
                              onMoveNext: () => ctrl.prefs.moveHomeCardInList(
                                isDesktop: isDesktopSurface,
                                visibleOrder: visibleCards,
                                card: id,
                                delta: 1,
                              ),
                              onCycleSpan: () => ctrl.prefs.setHomeCardSpan(
                                isDesktop: isDesktopSurface,
                                card: id,
                                span: _nextSpan(layout.spanOf(id), bp),
                              ),
                              onHide: () => ctrl.prefs.setHomeCardHidden(
                                isDesktop: isDesktopSurface,
                                card: id,
                                hidden: true,
                              ),
                              onDropReorder: (dragged) =>
                                  ctrl.prefs.reorderHomeCards(
                                    isDesktop: isDesktopSurface,
                                    dragged: dragged,
                                    target: id,
                                  ),
                              child: buildCardBody(
                                id,
                                compactChart: spanCols < totalCols,
                              ),
                            ),
                          );
                        }(),
                    ],
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _HomeLayoutEditBar extends StatelessWidget {
  const _HomeLayoutEditBar({
    required this.loc,
    required this.breakpointLabel,
    required this.hiddenCards,
    required this.cardTitle,
    required this.onAddCard,
    required this.onReset,
    required this.onDone,
  });

  final VlLocale loc;
  final String breakpointLabel;
  final List<HomeCardId> hiddenCards;
  final String Function(HomeCardId id) cardTitle;
  final ValueChanged<HomeCardId> onAddCard;
  final VoidCallback onReset;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    final title = switch (loc) {
      VlLocale.en => 'Customize Layout',
      VlLocale.zhTW => '調整佈局',
      VlLocale.ja => 'レイアウト編集',
      VlLocale.zhCN => '调整布局',
    };
    final resetLabel = switch (loc) {
      VlLocale.en => 'Reset',
      VlLocale.zhTW => '恢復預設',
      VlLocale.ja => 'リセット',
      VlLocale.zhCN => '恢复默认',
    };
    final doneLabel = switch (loc) {
      VlLocale.en => 'Done',
      VlLocale.zhTW => '完成',
      VlLocale.ja => '完了',
      VlLocale.zhCN => '完成',
    };
    final addLabel = switch (loc) {
      VlLocale.en => 'Add cards',
      VlLocale.zhTW => '添加卡片',
      VlLocale.ja => 'カードを追加',
      VlLocale.zhCN => '添加卡片',
    };

    return Container(
      key: const ValueKey('home-layout-edit-bar'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          left: BorderSide(color: t.primary.base, width: 3),
          top: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VlIcon('layout', size: 14, color: t.primary.text),
                  const SizedBox(width: 7),
                  Text(
                    title,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: t.primary.soft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      breakpointLabel,
                      style: TextStyle(
                        color: t.primary.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VlButton(
                    key: const ValueKey('home-layout-reset-btn'),
                    size: VlButtonSize.sm,
                    variant: VlButtonVariant.ghost,
                    icon: 'reset',
                    onPressed: onReset,
                    child: Text(resetLabel),
                  ),
                  const SizedBox(width: 6),
                  VlButton(
                    key: const ValueKey('home-layout-done-btn'),
                    size: VlButtonSize.sm,
                    variant: VlButtonVariant.primary,
                    shape: VlButtonShape.pill,
                    icon: 'check',
                    onPressed: onDone,
                    child: Text(doneLabel),
                  ),
                ],
              ),
            ],
          ),
          if (hiddenCards.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(height: 1, thickness: 1, color: t.dividerHairline),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  addLabel,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final id in hiddenCards)
                  InkWell(
                    key: ValueKey('home-layout-add-${id.id}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onAddCard(id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: t.secondary.soft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VlIcon('plus', size: 11, color: t.secondary.text),
                          const SizedBox(width: 4),
                          Text(
                            cardTitle(id),
                            style: TextStyle(
                              color: t.secondary.text,
                              fontSize: scale.fontXs,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EditableDashboardTile extends StatelessWidget {
  const _EditableDashboardTile({
    super.key,
    required this.id,
    required this.title,
    this.subtitle,
    required this.editing,
    required this.isDesktopDrag,
    required this.isMultiCol,
    required this.canMovePrev,
    required this.canMoveNext,
    required this.canResize,
    required this.canHide,
    required this.spanLabel,
    required this.onMovePrev,
    required this.onMoveNext,
    required this.onCycleSpan,
    required this.onHide,
    required this.onDropReorder,
    required this.child,
  });

  final HomeCardId id;
  final String title;
  final String? subtitle;
  final bool editing;
  final bool isDesktopDrag;
  final bool isMultiCol;
  final bool canMovePrev;
  final bool canMoveNext;
  final bool canResize;
  final bool canHide;
  final String spanLabel;
  final VoidCallback onMovePrev;
  final VoidCallback onMoveNext;
  final VoidCallback onCycleSpan;
  final VoidCallback onHide;
  final ValueChanged<HomeCardId> onDropReorder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!editing) return child;
    final t = context.vl;
    final scale = context.vlScale;

    Widget buildHeader() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: t.primary.soft.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(color: t.primary.base.withValues(alpha: 0.28)),
        ),
      ),
      child: Row(
        children: [
          VlIcon('tiles', size: 13, color: t.primary.text),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              subtitle != null ? '$title · $subtitle' : title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.primary.text,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          VlIconButton(
            key: ValueKey('home-card-prev-${id.id}'),
            icon: isMultiCol ? 'arrow-left' : 'arrow-up',
            size: VlIconButtonSize.sm,
            tone: VlIconButtonTone.neutral,
            disabled: !canMovePrev,
            onPressed: onMovePrev,
          ),
          const SizedBox(width: 2),
          VlIconButton(
            key: ValueKey('home-card-next-${id.id}'),
            icon: isMultiCol ? 'arrow-right' : 'arrow-down',
            size: VlIconButtonSize.sm,
            tone: VlIconButtonTone.neutral,
            disabled: !canMoveNext,
            onPressed: onMoveNext,
          ),
          if (canResize) ...[
            const SizedBox(width: 4),
            InkWell(
              key: ValueKey('home-card-span-${id.id}'),
              borderRadius: BorderRadius.circular(10),
              onTap: onCycleSpan,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(
                    color: t.primary.base.withValues(alpha: 0.45),
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  spanLabel,
                  style: TextStyle(
                    color: t.primary.text,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
          if (canHide) ...[
            const SizedBox(width: 4),
            VlIconButton(
              key: ValueKey('home-card-hide-${id.id}'),
              icon: 'close',
              size: VlIconButtonSize.sm,
              tone: VlIconButtonTone.neutral,
              onPressed: onHide,
            ),
          ],
        ],
      ),
    );

    final dragFeedback = Material(
      color: Colors.transparent,
      child: Container(
        width: 220,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.94),
          border: Border.all(color: t.primary.base, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VlIcon('tiles', size: 14, color: t.primary.text),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return DragTarget<HomeCardId>(
      onWillAcceptWithDetails: (details) => details.data != id,
      onAcceptWithDetails: (details) => onDropReorder(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        final framed = AnimatedContainer(
          duration: VlMotion.fast,
          curve: VlMotion.standard,
          decoration: BoxDecoration(
            border: Border.all(
              color: isHovered
                  ? t.primary.base
                  : t.primary.base.withValues(alpha: 0.42),
              width: isHovered ? 2.0 : 1.25,
            ),
            color: isHovered
                ? t.primary.soft.withValues(alpha: 0.22)
                : Colors.transparent,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              buildHeader(),
              IgnorePointer(
                ignoring: true,
                child: Opacity(opacity: 0.9, child: child),
              ),
            ],
          ),
        );

        if (isDesktopDrag) {
          return Draggable<HomeCardId>(
            data: id,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: dragFeedback,
            childWhenDragging: Opacity(opacity: 0.35, child: framed),
            child: framed,
          );
        }
        return LongPressDraggable<HomeCardId>(
          data: id,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: dragFeedback,
          childWhenDragging: Opacity(opacity: 0.35, child: framed),
          child: framed,
        );
      },
    );
  }
}

/// 2D Skyline Masonry / Waterfall grid supporting heterogeneous card column
/// spans (`1/3`, `1/2`, `2/3`, `full`). Each card is measured at its exact span
/// width and tucked cleanly into the lowest available contiguous column slot,
/// eliminating vertical voids between cards of different heights.
class _MasonrySpanGrid extends MultiChildRenderObjectWidget {
  const _MasonrySpanGrid({
    required this.totalCols,
    required this.mainAxisSpacing,
    required this.crossAxisSpacing,
    required super.children,
  });

  final int totalCols;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMasonrySpanGrid(
        math.max(1, totalCols),
        mainAxisSpacing,
        crossAxisSpacing,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMasonrySpanGrid renderObject,
  ) {
    renderObject
      ..totalCols = totalCols
      ..mainAxisSpacing = mainAxisSpacing
      ..crossAxisSpacing = crossAxisSpacing;
  }
}

class _MasonrySpanParentData extends ContainerBoxParentData<RenderBox> {
  int colSpan = 1;
}

class _MasonrySpanItem extends ParentDataWidget<_MasonrySpanParentData> {
  const _MasonrySpanItem({
    super.key,
    required this.colSpan,
    required super.child,
  });

  final int colSpan;

  @override
  void applyParentData(RenderObject renderObject) {
    final pd = renderObject.parentData! as _MasonrySpanParentData;
    if (pd.colSpan != colSpan) {
      pd.colSpan = colSpan;
      final parent = renderObject.parent;
      if (parent is RenderObject) parent.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _MasonrySpanGrid;
}

class _RenderMasonrySpanGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MasonrySpanParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MasonrySpanParentData> {
  _RenderMasonrySpanGrid(
    this._totalCols,
    this._mainAxisSpacing,
    this._crossAxisSpacing,
  );

  int _totalCols;
  double _mainAxisSpacing;
  double _crossAxisSpacing;

  int get totalCols => _totalCols;
  set totalCols(int value) {
    final next = math.max(1, value);
    if (_totalCols == next) return;
    _totalCols = next;
    markNeedsLayout();
  }

  double get mainAxisSpacing => _mainAxisSpacing;
  set mainAxisSpacing(double value) {
    if (_mainAxisSpacing == value) return;
    _mainAxisSpacing = value;
    markNeedsLayout();
  }

  double get crossAxisSpacing => _crossAxisSpacing;
  set crossAxisSpacing(double value) {
    if (_crossAxisSpacing == value) return;
    _crossAxisSpacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MasonrySpanParentData) {
      child.parentData = _MasonrySpanParentData();
    }
  }

  double _computeSkylineHeight(
    double maxW,
    double Function(RenderBox child, double childW) measureHeight, {
    bool placeChildren = false,
  }) {
    final cols = math.max(1, _totalCols);
    final colW = math.max(
      1.0,
      (maxW - _crossAxisSpacing * (cols - 1)) / cols,
    );
    final colHeights = List<double>.filled(cols, 0.0);

    var child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _MasonrySpanParentData;
      final span = pd.colSpan.clamp(1, cols);
      final childW = span * colW + (span - 1) * _crossAxisSpacing;
      final childH = measureHeight(child, childW);

      var bestCol = 0;
      var bestTop = double.infinity;
      for (var c = 0; c <= cols - span; c++) {
        var slotTop = 0.0;
        for (var k = c; k < c + span; k++) {
          if (colHeights[k] > slotTop) slotTop = colHeights[k];
        }
        if (slotTop < bestTop - 0.5) {
          bestTop = slotTop;
          bestCol = c;
        }
      }

      final x = bestCol * (colW + _crossAxisSpacing);
      final y = bestTop > 0.0 ? bestTop + _mainAxisSpacing : 0.0;
      if (placeChildren) {
        pd.offset = Offset(x, y);
      }
      final nextBottom = y + childH;
      for (var k = bestCol; k < bestCol + span; k++) {
        colHeights[k] = nextBottom;
      }
      child = pd.nextSibling;
    }

    var totalH = 0.0;
    for (final h in colHeights) {
      if (h > totalH) totalH = h;
    }
    return totalH;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
    final totalH = _computeSkylineHeight(
      maxW,
      (child, childW) =>
          child.getDryLayout(BoxConstraints.tightFor(width: childW)).height,
    );
    return constraints.constrain(Size(maxW, totalH));
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    if (!width.isFinite) return 0.0;
    return _computeSkylineHeight(
      width,
      (child, childW) => child.getMinIntrinsicHeight(childW),
    );
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    if (!width.isFinite) return 0.0;
    return _computeSkylineHeight(
      width,
      (child, childW) => child.getMaxIntrinsicHeight(childW),
    );
  }

  @override
  void performLayout() {
    final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
    final totalH = _computeSkylineHeight(
      maxW,
      (child, childW) {
        child.layout(
          BoxConstraints.tightFor(width: childW),
          parentUsesSize: true,
        );
        return child.size.height;
      },
      placeChildren: true,
    );
    size = constraints.constrain(Size(maxW, totalH));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class CurveKpiGrid extends StatelessWidget {
  const CurveKpiGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
        final cols = w >= 440 ? (w / 220).floor().clamp(1, 4) : 1;
        final rows = <Widget>[];
        for (var r = 0; r < children.length; r += cols) {
          if (r > 0 && cols > 1) rows.add(const SizedBox(height: 8));
          final rowChildren = <Widget>[];
          for (var c = 0; c < cols; c++) {
            if (c > 0) rowChildren.add(const SizedBox(width: 8));
            final idx = r + c;
            rowChildren.add(
              Expanded(
                child: idx < children.length
                    ? children[idx]
                    : const SizedBox.shrink(),
              ),
            );
          }
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rowChildren,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class CurveKpiTileCard extends StatelessWidget {
  const CurveKpiTileCard({
    super.key,
    required this.stripeColor,
    required this.title,
    this.badgeLabel,
    required this.badgePrimaryTone,
    this.secondaryBadgeLabel,
    required this.valueText,
    required this.subText,
    this.severity,
  });

  final Color stripeColor;
  final String title;
  final String? badgeLabel;
  final bool badgePrimaryTone;
  final String? secondaryBadgeLabel;
  final String valueText;
  final String subText;
  final DoseSeverityInfo? severity;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      color: t.bgSurface,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: stripeColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 11,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: scale.fontMd,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (badgeLabel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgePrimaryTone
                                        ? t.primary.soft
                                        : t.secondary.soft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    badgeLabel!,
                                    style: TextStyle(
                                      color: badgePrimaryTone
                                          ? t.primary.text
                                          : t.secondary.text,
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (secondaryBadgeLabel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0284C7,
                                    ).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    secondaryBadgeLabel!,
                                    style: TextStyle(
                                      color: const Color(0xFF0284C7),
                                      fontSize: scale.fontXs,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          _KpiSubText(
                            text: subText,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: scale.fontXs,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 9,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            valueText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontLg,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (severity != null) DoseDotsRow(info: severity!),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiSubText extends StatelessWidget {
  const _KpiSubText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final parts = text.split(' · ');
    if (parts.length <= 1) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 1,
      children: [
        for (final part in parts)
          Text(
            part,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
      ],
    );
  }
}

class ActiveDdiAlertPanel extends StatelessWidget {
  const ActiveDdiAlertPanel({
    super.key,
    required this.warnings,
    required this.allDrugs,
    required this.loc,
    required this.msg,
  });

  final List<ActiveDdiWarning> warnings;
  final List<DrugRecord> allDrugs;
  final VlLocale loc;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final hasHighRisk = warnings.any((w) => isHighRiskDdi(w.severity));
    final topColor = ddiSeverityColor(warnings.first.severity);

    return Container(
      decoration: BoxDecoration(
        color: topColor.withValues(alpha: 0.08),
        border: Border(left: BorderSide(color: topColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 6),
            child: Row(
              children: [
                VlIcon('warning', size: 13, color: topColor),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    msg.curve.activeDdiTitle(warnings.length),
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < warnings.length; i++)
            _ActiveDdiHomeRow(
              warning: warnings[i],
              allDrugs: allDrugs,
              loc: loc,
              msg: msg,
            ),
          if (hasHighRisk) ...[
            Container(height: 1, color: topColor.withValues(alpha: 0.16)),
            const HighRiskMedicalPromptBar(compact: true),
          ],
        ],
      ),
    );
  }
}

class _ActiveDdiHomeRow extends StatelessWidget {
  const _ActiveDdiHomeRow({
    required this.warning,
    required this.allDrugs,
    required this.loc,
    required this.msg,
  });

  final ActiveDdiWarning warning;
  final List<DrugRecord> allDrugs;
  final VlLocale loc;
  final TvpMessages msg;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final sevColor = ddiSeverityColor(warning.severity);
    final sevLabel = ddiSeverityLabel(warning.severity, msg);
    final nameA = resolveDisplayDrugName(
      warning.drugAId,
      warning.drugAName,
      allDrugs,
      loc,
    );
    final nameB = resolveDisplayDrugName(
      warning.drugBId,
      warning.drugBName,
      allDrugs,
      loc,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 4, 11, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$nameA + $nameB',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: sevColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  sevLabel,
                  style: TextStyle(
                    color: sevColor,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            warning.summaryForCode(loc.name),
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontSm,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            msg.curve.ddiActiveUntil(
              formatCompactDateTimeFromHours(warning.activeUntilH),
            ),
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
