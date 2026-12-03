import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/date_time_utils.dart';
import '../../state/substance_colors_store.dart';
import '../widgets/flat_ui.dart';
import '../widgets/tolerance_timeline_chart.dart';

enum _ToleranceWindow { month1, month2, month6 }

/// Secondary page combining PsychonautWiki Journal's Tolerance Chart with the
/// PK/PD Receptor Downregulation ODE model (`1 - R(t)` continuous 0%–100% curve,
/// receptor sensitivity `R(t)`, dynamic `EC50` magnification, `k_down` & `k_rec`).
class ToleranceDetailView extends StatefulWidget {
  const ToleranceDetailView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<ToleranceDetailView> createState() => _ToleranceDetailViewState();
}

class _ToleranceDetailViewState extends State<ToleranceDetailView> {
  _ToleranceWindow _window = _ToleranceWindow.month2;

  double get _windowDays => switch (_window) {
    _ToleranceWindow.month1 => 30.0,
    _ToleranceWindow.month2 => 60.0,
    _ToleranceWindow.month6 => 180.0,
  };

  String _title(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Tolerance Analysis',
    VlLocale.zhTW => '耐受性與受體下調分析',
    VlLocale.ja => '耐性・受容体ダウンレギュレーション分析',
    VlLocale.zhCN => '耐受性与受体下调分析',
  };

  String _winLabel(_ToleranceWindow w, VlLocale loc) => switch (loc) {
    VlLocale.en => switch (w) {
      _ToleranceWindow.month1 => '1 Mo',
      _ToleranceWindow.month2 => '2 Mo',
      _ToleranceWindow.month6 => '6 Mo',
    },
    VlLocale.zhTW => switch (w) {
      _ToleranceWindow.month1 => '過去1個月',
      _ToleranceWindow.month2 => '過去2個月',
      _ToleranceWindow.month6 => '過去6個月',
    },
    VlLocale.ja => switch (w) {
      _ToleranceWindow.month1 => '過去1ヶ月',
      _ToleranceWindow.month2 => '過去2ヶ月',
      _ToleranceWindow.month6 => '過去6ヶ月',
    },
    VlLocale.zhCN => switch (w) {
      _ToleranceWindow.month1 => '过去1个月',
      _ToleranceWindow.month2 => '过去2个月',
      _ToleranceWindow.month6 => '过去6个月',
    },
  };

  String _odeCurveHeader(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Receptor Tolerance Curve · 1 - R(t)',
    VlLocale.zhTW => 'PK/PD 受體下調耐藥曲線 · 1 - R(t)',
    VlLocale.ja => 'PK/PD 受容体耐性曲線 · 1 - R(t)',
    VlLocale.zhCN => 'PK/PD 受体下调耐药曲线 · 1 - R(t)',
  };

  String _journalChartHeader(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Tolerance Timeline',
    VlLocale.zhTW => '耐受週期時間軸',
    VlLocale.ja => '耐性タイムライン',
    VlLocale.zhCN => '耐受周期时间轴',
  };

  String _fullLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Full tolerance',
    VlLocale.zhTW => '完全耐受',
    VlLocale.ja => '完全耐性',
    VlLocale.zhCN => '完全耐受',
  };

  String _halfLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Half tolerance',
    VlLocale.zhTW => '耐受性減半',
    VlLocale.ja => '耐性半減',
    VlLocale.zhCN => '耐受性减半',
  };

  String _zeroLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Zero tolerance',
    VlLocale.zhTW => '耐受性完全消退',
    VlLocale.ja => '耐性完全消失',
    VlLocale.zhCN => '耐受性完全消退',
  };

  String _sensitivityLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Receptor R(t) · EC50 shift',
    VlLocale.zhTW => '受體敏感度 R(t) · EC50 倍率',
    VlLocale.ja => '受容体感受性 R(t) · EC50 倍率',
    VlLocale.zhCN => '受体敏感度 R(t) · EC50 倍率',
  };

  String _paramsLabel(VlLocale loc) => switch (loc) {
    VlLocale.en => 'ODE parameters',
    VlLocale.zhTW => '模型參數 (k_down / k_rec)',
    VlLocale.ja => 'ODE パラメータ',
    VlLocale.zhCN => '模型参数 (k_down / k_rec)',
  };

  String _crossText(VlLocale loc, String groupLabel) => switch (loc) {
    VlLocale.en => 'Cross-tolerance with $groupLabel',
    VlLocale.zhTW => '與 $groupLabel 的交叉耐受性',
    VlLocale.ja => '$groupLabel との交差耐性',
    VlLocale.zhCN => '与 $groupLabel 的交叉耐受性',
  };

  String _activeBadge(VlLocale loc, int pct) => switch (loc) {
    VlLocale.en => 'Tol $pct%',
    VlLocale.zhTW => '耐藥 $pct%',
    VlLocale.ja => '耐性 $pct%',
    VlLocale.zhCN => '耐药 $pct%',
  };

  String _clearedBadge(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Baseline',
    VlLocale.zhTW => '已消退',
    VlLocale.ja => '基準値',
    VlLocale.zhCN => '已消退',
  };

  String _etaSuffix(VlLocale loc, double timeH) {
    final dt = epochHoursToDateTime(timeH);
    final d = '${dt.month}/${dt.day}';
    return switch (loc) {
      VlLocale.en => ' · est. $d',
      VlLocale.zhTW => ' · 預計 $d',
      VlLocale.ja => ' · 目安 $d',
      VlLocale.zhCN => ' · 预计 $d',
    };
  }

  String _emptyTitle(VlLocale loc) => switch (loc) {
    VlLocale.en => 'No tolerance data yet',
    VlLocale.zhTW => '暫無耐受性預測記錄',
    VlLocale.ja => '耐性予測データがありません',
    VlLocale.zhCN => '暂无耐受性预测记录',
  };

  String _emptyDesc(VlLocale loc) => switch (loc) {
    VlLocale.en =>
      'Record psychoactive doses to simulate receptor downregulation 1 - R(t) and effect attenuation automatically.',
    VlLocale.zhTW => '記錄精神活性物質用藥後，系統將透過 PK/PD 受體下調模型自動模擬耐藥曲線並連動藥效折損。',
    VlLocale.ja => '向精神性物質の服用を記録すると、PK/PD受容体モデルで耐性推移と薬効減衰を自動計算します。',
    VlLocale.zhCN => '记录精神活性物质用药后，系统将通过 PK/PD 受体下调模型自动模拟耐药曲线并联动药效折损。',
  };

  String _legendFull(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Full tolerance',
    VlLocale.zhTW => '高耐受期',
    VlLocale.ja => '高耐性期',
    VlLocale.zhCN => '高耐受期',
  };

  String _legendHalf(VlLocale loc) => switch (loc) {
    VlLocale.en => 'Decaying to baseline',
    VlLocale.zhTW => '減半至消退期',
    VlLocale.ja => '半減〜回復期',
    VlLocale.zhCN => '减半至消退期',
  };

  String _disclaimerText(VlLocale loc) => switch (loc) {
    VlLocale.en =>
      'Model: dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R, linked to the PK/PD Hill effect curve via EC50/R(t) right-shift (preserving high-dose breakthrough). Estimates vary individually.',
    VlLocale.zhTW =>
      '模型方程：dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R，透過 EC50/R(t) 量效右移聯動 PK/PD 主觀藥效曲線（保留高劑量突破風險）。數值僅供參考，存在個體差異。',
    VlLocale.ja =>
      'モデル式：dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R。EC50/R(t) の用量反応右シフトにより PK/PD 主観薬効曲線へ連動しています（高用量時の突破リスクを保持）。',
    VlLocale.zhCN =>
      '模型方程：dR/dt = k_rec·(1 - R) - k_down·[C/(C+EC50)]·R，通过 EC50/R(t) 量效右移联动 PK/PD 主观药效曲线（保留高剂量突破风险）。数值仅供参考，存在个体差异。',
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final loc = ctrl.locale.locale;
        final nowH = DateTime.now().millisecondsSinceEpoch / 3600000.0;
        final futurePadH = 7.0 * 24.0;
        final windowStartH = nowH - _windowDays * 24.0;
        final windowEndH = nowH + futurePadH;

        final states = [
          for (final s in ctrl.engine.toleranceStates)
            if (s.segments.any(
                  (seg) => seg.endH >= windowStartH && seg.startH <= windowEndH,
                ) ||
                s.isActive)
              s,
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: _title(loc)),
              const SizedBox(height: 10),
            ],
            VlSegmentedControl<_ToleranceWindow>(
              value: _window,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                for (final w in _ToleranceWindow.values)
                  VlSegmentOption(value: w, label: _winLabel(w, loc)),
              ],
              onChanged: (next) => setState(() => _window = next),
            ),
            const SizedBox(height: 12),
            if (states.isEmpty)
              Container(
                color: t.bgSurface,
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: VlEmptyState(
                  compact: true,
                  shape: M3ShapeName.clover4,
                  icon: 'clock',
                  title: _emptyTitle(loc),
                  description: _emptyDesc(loc),
                ),
              )
            else ...[
              // 1. Continuous 0%–100% PK/PD Receptor Downregulation Curve: 1 - R(t)
              FlatSectionHeader(
                title: _odeCurveHeader(loc),
                meta: '0% – 100%',
              ),
              const SizedBox(height: 6),
              Container(
                color: t.bgSurface,
                padding: EdgeInsets.all(scale.panePad),
                child: ReceptorToleranceCurveChart(
                  states: states,
                  windowStartH: windowStartH,
                  windowEndH: windowEndH,
                  nowH: nowH,
                  height: scale.isPhone ? 172 : 206,
                ),
              ),
              const SizedBox(height: 14),
              // 2. PsychonautWiki Journal-style Horizontal Tolerance Timeline
              FlatSectionHeader(title: _journalChartHeader(loc)),
              const SizedBox(height: 6),
              Container(
                color: t.bgSurface,
                padding: EdgeInsets.all(scale.panePad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ToleranceTimelineChart(
                      states: states,
                      windowStartH: windowStartH,
                      windowEndH: windowEndH,
                      nowH: nowH,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 8,
                              color: t.primary.base,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _legendFull(loc),
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 8,
                              color: t.primary.base.withValues(alpha: 0.36),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _legendHalf(loc),
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: scale.fontXs,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 3. Per-substance borderless breakdown cards
              for (var i = 0; i < states.length; i++) ...[
                if (i > 0) const SizedBox(height: 14),
                _buildSubstanceCard(
                  context: context,
                  ctrl: ctrl,
                  loc: loc,
                  state: states[i],
                  nowH: nowH,
                ),
              ],
              const SizedBox(height: 14),
              Text(
                _disclaimerText(loc),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  height: 1.45,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildSubstanceCard({
    required BuildContext context,
    required ValenceAppController ctrl,
    required VlLocale loc,
    required SubstanceToleranceState state,
    required double nowH,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    final colorKey = resolveSubstanceColorKey(
      groupId: state.groupId,
      drugId: state.drugId,
      name: state.name,
    );
    final color = ctrl.colors.getSubstanceFlutterColor(colorKey);
    final name = getDrugPrimaryNameFromParts(
      drugId: state.drugId,
      name: state.name,
      zhName: state.zhName,
      locale: loc,
    );
    final pct = (state.currentTolerance * 100).round();
    final rPct = (state.currentReceptorR * 100).round();
    final halfText =
        formatToleranceDaysRange(state.profile.halfRangeDays, loc) +
        (state.estimatedHalfTimeH != null && state.estimatedHalfTimeH! > nowH
            ? _etaSuffix(loc, state.estimatedHalfTimeH!)
            : '');
    final zeroText =
        formatToleranceDaysRange(state.profile.zeroRangeDays, loc) +
        (state.estimatedZeroTimeH != null && state.estimatedZeroTimeH! > nowH
            ? _etaSuffix(loc, state.estimatedZeroTimeH!)
            : '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: scale.fontMd,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                color: state.isActive ? t.primary.soft : t.bgActivity,
                child: Text(
                  state.isActive
                      ? _activeBadge(loc, pct)
                      : _clearedBadge(loc),
                  style: TextStyle(
                    color: state.isActive ? t.primary.text : t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          color: t.bgSurface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kvRow(
                context,
                label: _sensitivityLabel(loc),
                value: '$rPct% · ×${state.ec50Multiplier.toStringAsFixed(2)}',
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(
                context,
                label: _paramsLabel(loc),
                value:
                    '${state.profile.kDown.toStringAsFixed(3)} / ${state.profile.kRec.toStringAsFixed(4)} h⁻¹',
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(
                context,
                label: _fullLabel(loc),
                value: formatToleranceBuildSpeed(state.profile.buildSpeed, loc),
              ),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(context, label: _halfLabel(loc), value: halfText),
              Divider(height: 1, thickness: 1, color: t.dividerHairline),
              _kvRow(context, label: _zeroLabel(loc), value: zeroText),
              if (state.profile.crossToleranceGroup != null) ...[
                Divider(height: 1, thickness: 1, color: t.dividerHairline),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    _crossText(
                      loc,
                      formatCrossToleranceGroupLabel(
                        state.profile.crossToleranceGroup!,
                        loc,
                      ),
                    ),
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _kvRow(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final t = context.vl;
    final scale = context.vlScale;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            flex: 5,
            child: Text(
              label,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontSm,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
