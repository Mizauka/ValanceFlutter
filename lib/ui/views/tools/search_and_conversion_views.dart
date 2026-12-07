import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart';
import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../../state/substance_colors_store.dart';
import '../../widgets/emergency_help_sheet.dart';
import '../../widgets/flat_ui.dart';
import '../insights/insights_models.dart';
import 'tools_math.dart';

/// 5. Offline Pillbox / Medication Identifier (`识别药盒`)
class PillboxIdentifyToolView extends StatefulWidget {
  const PillboxIdentifyToolView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<PillboxIdentifyToolView> createState() =>
      _PillboxIdentifyToolViewState();
}

enum _PillboxFormFilter { all, oral, injection, topical }

class _PillboxIdentifyToolViewState extends State<PillboxIdentifyToolView> {
  String _query = '';
  _PillboxFormFilter _form = _PillboxFormFilter.all;

  bool _matchesForm(DrugRecord d) {
    if (_form == _PillboxFormFilter.all) return true;
    final routes = d.routes.map((r) => r.route.toLowerCase()).toSet();
    return switch (_form) {
      _PillboxFormFilter.all => true,
      _PillboxFormFilter.oral =>
        routes.contains('oral') || routes.contains('sublingual'),
      _PillboxFormFilter.injection =>
        routes.contains('injection') ||
            routes.contains('im') ||
            routes.contains('sc') ||
            routes.contains('iv'),
      _PillboxFormFilter.topical =>
        routes.contains('gel') ||
            routes.contains('transdermal') ||
            routes.contains('patchapply'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final qLower = _query.trim().toLowerCase();
        final matches = [
          for (final d in ctrl.engine.allDrugs)
            if (ctrl.isDrugVisible(d) &&
                _matchesForm(d) &&
                ctrl.engine.matchesDrugQuery(d, qLower))
              d,
        ].take(40).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolPillboxTitle),
              const SizedBox(height: 10),
            ],
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: t.info.soft,
                border: Border(left: BorderSide(color: t.info.base, width: 3)),
              ),
              child: Text(
                it.pillboxOfflineNote,
                style: TextStyle(
                  color: t.info.text,
                  fontSize: scale.fontXs,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 10),
            VlInput(
              key: const ValueKey('tool-pillbox-search-input'),
              placeholder: it.pillboxSearchHint,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            VlSegmentedControl<_PillboxFormFilter>(
              value: _form,
              surface: VlSegmentSurface.activity,
              fullWidth: true,
              options: [
                VlSegmentOption(
                  value: _PillboxFormFilter.all,
                  label: it.pillboxFormAll,
                ),
                VlSegmentOption(
                  value: _PillboxFormFilter.oral,
                  label: it.pillboxFormOral,
                ),
                VlSegmentOption(
                  value: _PillboxFormFilter.injection,
                  label: it.pillboxFormInjection,
                ),
                VlSegmentOption(
                  value: _PillboxFormFilter.topical,
                  label: it.pillboxFormTopical,
                ),
              ],
              onChanged: (v) => setState(() => _form = v),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < matches.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _PillboxMatchCard(ctrl: ctrl, drug: matches[i], loc: loc),
            ],
          ],
        );
      },
    );
  }
}

class _PillboxMatchCard extends StatelessWidget {
  const _PillboxMatchCard({
    required this.ctrl,
    required this.drug,
    required this.loc,
  });

  final ValenceAppController ctrl;
  final DrugRecord drug;
  final VlLocale loc;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final it = ctrl.messages.insightsTools;
    final accent = ctrl.colors.getSubstanceFlutterColor(
      resolveSubstanceColorKey(
        groupId: drug.groupId,
        drugId: drug.drugId,
        name: drug.name,
      ),
    );
    final primary = getDrugPrimaryName(drug, loc);
    final secondary = getDrugSecondaryName(drug, loc);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          left: BorderSide(color: accent, width: 3),
          top: BorderSide(color: t.dividerHairline),
          right: BorderSide(color: t.dividerHairline),
          bottom: BorderSide(color: t.dividerHairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontBase,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (secondary.isNotEmpty)
                      Text(
                        secondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: scale.fontXs,
                        ),
                      ),
                  ],
                ),
              ),
              if (drug.category != null && drug.category!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  color: t.bgChip,
                  child: Text(
                    drug.category!,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (drug.aliases.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              drug.aliases.take(6).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  drug.routes
                      .map((r) => getLocalizedRouteLabel(r.route, loc))
                      .take(4)
                      .join(' / '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                ),
              ),
              VlButton(
                size: VlButtonSize.sm,
                variant: VlButtonVariant.secondary,
                onPressed: () => ctrl.workbench.openDrugDetailTab(drug, loc),
                child: Text(it.pillboxDetailBtn),
              ),
              const SizedBox(width: 6),
              VlButton(
                size: VlButtonSize.sm,
                variant: VlButtonVariant.primary,
                onPressed: () => ctrl.workbench.openAddDoseTab(
                  presetDrugId: drug.drugId,
                  locale: loc,
                ),
                child: Text(it.pillboxQuickLogBtn),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 6. Pharmacology Search (`药理搜寻`)
class PharmacologySearchToolView extends StatefulWidget {
  const PharmacologySearchToolView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<PharmacologySearchToolView> createState() =>
      _PharmacologySearchToolViewState();
}

enum _PharmSort { name, hlAsc, hlDesc, bioDesc }

class _PharmacologySearchToolViewState
    extends State<PharmacologySearchToolView> {
  String _query = '';
  String _route = 'all';
  _PharmSort _sort = _PharmSort.hlAsc;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final qLower = _query.trim().toLowerCase();
        final list = <DrugRecord>[
          for (final d in ctrl.engine.allDrugs)
            if (ctrl.isDrugVisible(d) &&
                ctrl.engine.matchesDrugQuery(d, qLower) &&
                (_route == 'all' ||
                    d.routes.any((r) => r.route.toLowerCase() == _route)))
              d,
        ];
        list.sort((a, b) {
          switch (_sort) {
            case _PharmSort.name:
              return getDrugPrimaryName(a, loc).compareTo(
                getDrugPrimaryName(b, loc),
              );
            case _PharmSort.hlAsc:
              final ha = extractDrugHalfLifeH(a) ?? 1e9;
              final hb = extractDrugHalfLifeH(b) ?? 1e9;
              return ha.compareTo(hb);
            case _PharmSort.hlDesc:
              final ha = extractDrugHalfLifeH(a) ?? -1.0;
              final hb = extractDrugHalfLifeH(b) ?? -1.0;
              return hb.compareTo(ha);
            case _PharmSort.bioDesc:
              final ba = a.parameters['bioavailability'] ?? -1.0;
              final bb = b.parameters['bioavailability'] ?? -1.0;
              return bb.compareTo(ba);
          }
        });

        final shown = list.take(50).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolPharmSearchTitle),
              const SizedBox(height: 10),
            ],
            VlInput(
              key: const ValueKey('tool-pharm-search-input'),
              placeholder: ctrl.messages.library.searchPlaceholder,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: VlSelect<String>(
                    value: _route,
                    options: [
                      VlSelectOption(value: 'all', label: it.pharmFilterRouteAll),
                      for (final r in const [
                        'oral',
                        'sublingual',
                        'injection',
                        'gel',
                        'insufflated',
                        'iv',
                      ])
                        VlSelectOption(
                          value: r,
                          label: getLocalizedRouteLabel(r, loc),
                        ),
                    ],
                    onChanged: (v) => setState(() => _route = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: VlSelect<_PharmSort>(
                    value: _sort,
                    options: [
                      VlSegmentOption(
                        value: _PharmSort.name,
                        label: it.pharmSortName,
                      ),
                      VlSegmentOption(
                        value: _PharmSort.hlAsc,
                        label: it.pharmSortHlAsc,
                      ),
                      VlSegmentOption(
                        value: _PharmSort.hlDesc,
                        label: it.pharmSortHlDesc,
                      ),
                      VlSegmentOption(
                        value: _PharmSort.bioDesc,
                        label: it.pharmSortBioDesc,
                      ),
                    ]
                        .map(
                          (o) => VlSelectOption(value: o.value, label: o.label),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _sort = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _PharmRowCard(ctrl: ctrl, drug: shown[i], loc: loc),
            ],
            if (list.length > shown.length)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${shown.length} / ${list.length}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PharmRowCard extends StatelessWidget {
  const _PharmRowCard({
    required this.ctrl,
    required this.drug,
    required this.loc,
  });

  final ValenceAppController ctrl;
  final DrugRecord drug;
  final VlLocale loc;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final hl = extractDrugHalfLifeH(drug);
    final bio = drug.parameters['bioavailability'];
    final vd = drug.parameters['volume_of_distribution'];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => ctrl.workbench.openDrugDetailTab(drug, loc),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: t.bgSurface,
          border: Border.all(color: t.dividerHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    getDrugPrimaryName(drug, loc),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                VlIcon('chevron-right', size: 12, color: t.textMuted),
              ],
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (hl != null)
                  _TinySharpBadge(
                    't½ ${formatCompactDurationH(hl, loc)}',
                    bg: t.primary.soft,
                    fg: t.primary.text,
                  ),
                if (bio != null)
                  _TinySharpBadge(
                    'F ${(bio * 100).round()}%',
                    bg: t.secondary.soft,
                    fg: t.secondary.text,
                  ),
                if (vd != null)
                  _TinySharpBadge(
                    'Vd ${formatDoseAmount(vd)} L/kg',
                    bg: t.bgChip,
                    fg: t.textSecondary,
                  ),
                if (drug.molecularWeight > 0)
                  _TinySharpBadge(
                    'MW ${drug.molecularWeight.toStringAsFixed(1)}',
                    bg: t.bgChip,
                    fg: t.textMuted,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 7. Receptor Search (`受体搜寻`)
class ReceptorSearchToolView extends StatefulWidget {
  const ReceptorSearchToolView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<ReceptorSearchToolView> createState() => _ReceptorSearchToolViewState();
}

class _ReceptorSearchToolViewState extends State<ReceptorSearchToolView> {
  String _selectedSystem = 'all';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.prefs, ctrl.locale]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final qLower = _query.trim().toLowerCase();

        final profiles = <DrugReceptorProfile>[
          for (final d in ctrl.engine.allDrugs)
            if (ctrl.isDrugVisible(d) && ctrl.engine.matchesDrugQuery(d, qLower))
              classifyDrugReceptorProfile(d),
        ];
        final filtered = [
          for (final p in profiles)
            if (_selectedSystem == 'all' ||
                p.systemIds.contains(_selectedSystem))
              p,
        ].take(50).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolReceptorSearchTitle),
              const SizedBox(height: 10),
            ],
            VlInput(
              key: const ValueKey('tool-receptor-search-input'),
              placeholder: ctrl.messages.library.searchPlaceholder,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            VlSelect<String>(
              key: const ValueKey('tool-receptor-system-select'),
              value: _selectedSystem,
              options: [
                VlSelectOption(value: 'all', label: it.receptorFilterAll),
                for (final sys in kReceptorSystems)
                  VlSelectOption(
                    value: sys.id,
                    label: it.receptorLabel(sys.id),
                  ),
              ],
              onChanged: (v) => setState(() => _selectedSystem = v),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < filtered.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    ctrl.workbench.openDrugDetailTab(filtered[i].drug, loc),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    border: Border.all(color: t.dividerHairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              getDrugPrimaryName(filtered[i].drug, loc),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          VlIcon('chevron-right', size: 12, color: t.textMuted),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final sid in filtered[i].systemIds)
                            _TinySharpBadge(
                              it.receptorLabel(sid),
                              bg: t.primary.soft,
                              fg: t.primary.text,
                            ),
                          if (filtered[i].primaryIc50 != null)
                            _TinySharpBadge(
                              'IC50 ${formatDoseAmount(filtered[i].primaryIc50!)} ${filtered[i].ic50Unit ?? 'ng/mL'}',
                              bg: t.secondary.soft,
                              fg: t.secondary.text,
                            ),
                          if (filtered[i].secondaryIc50 != null)
                            _TinySharpBadge(
                              'NET IC50 ${formatDoseAmount(filtered[i].secondaryIc50!)} ${filtered[i].ic50Unit ?? 'ng/mL'}',
                              bg: t.bgChip,
                              fg: t.textSecondary,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// 8. Diazepam Equivalent Converter (`地西泮等效量`)
class DiazepamEquivalentToolView extends StatefulWidget {
  const DiazepamEquivalentToolView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<DiazepamEquivalentToolView> createState() =>
      _DiazepamEquivalentToolViewState();
}

class _DiazepamEquivalentToolViewState
    extends State<DiazepamEquivalentToolView> {
  String _selectedId = 'alprazolam';
  final TextEditingController _doseCtrl = TextEditingController(text: '0.5');

  @override
  void dispose() {
    _doseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final source = kBenzodiazepineEquivalents.firstWhere(
          (e) => e.id == _selectedId,
          orElse: () => kBenzodiazepineEquivalents.first,
        );
        final dose = double.tryParse(_doseCtrl.text.trim()) ?? 0.0;
        final diazepamMg = convertToDiazepamMg(source, dose);

        String entryLabel(BenzodiazepineEquivEntry e) =>
            it.isZh ? '${e.zhName} (${e.enName})' : e.enName;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolDiazepamTitle),
              const SizedBox(height: 10),
            ],
            Container(
              padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
              decoration: BoxDecoration(
                color: t.warning.soft,
                border: Border(
                  left: BorderSide(color: t.warning.base, width: 3),
                ),
              ),
              child: Text(
                it.bzdWarningText,
                style: TextStyle(
                  color: t.warning.text,
                  fontSize: scale.fontXs,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              it.bzdSourceLabel,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            VlSelect<String>(
              key: const ValueKey('tool-bzd-select'),
              value: source.id,
              options: [
                for (final e in kBenzodiazepineEquivalents)
                  VlSelectOption(value: e.id, label: entryLabel(e)),
              ],
              onChanged: (v) => setState(() => _selectedId = v),
            ),
            const SizedBox(height: 10),
            Text(
              it.bzdDoseLabel,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            VlInput(
              key: const ValueKey('tool-bzd-dose-input'),
              controller: _doseCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    it.bzdEquivalentResult,
                    style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatDoseAmount(diazepamMg)} mg',
                    key: const ValueKey('tool-bzd-result-text'),
                    style: TextStyle(
                      color: t.primary.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FlatSectionHeader(title: it.bzdTableHeader),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < kBenzodiazepineEquivalents.length; i++) ...[
                    if (i > 0) Container(height: 1, color: t.dividerHairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entryLabel(kBenzodiazepineEquivalents[i]),
                                  style: TextStyle(
                                    color:
                                        kBenzodiazepineEquivalents[i].id ==
                                            source.id
                                        ? t.primary.text
                                        : t.textPrimary,
                                    fontSize: scale.fontSm,
                                    fontWeight:
                                        kBenzodiazepineEquivalents[i].id ==
                                            source.id
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  't½ ${kBenzodiazepineEquivalents[i].halfLifeRange} · ref ${formatDoseAmount(kBenzodiazepineEquivalents[i].mgPer10mgDiazepam)} mg = 10 mg',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 10.5,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '≈ ${formatDoseAmount(convertFromDiazepamMg(kBenzodiazepineEquivalents[i], diazepamMg))} mg',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 9. Opioid MME Calculator (`鸦片类 MME`)
class OpioidMmeToolView extends StatefulWidget {
  const OpioidMmeToolView({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  State<OpioidMmeToolView> createState() => _OpioidMmeToolViewState();
}

class _OpioidMmeToolViewState extends State<OpioidMmeToolView> {
  String _selectedId = 'oxycodone';
  final TextEditingController _doseCtrl = TextEditingController(text: '20');
  final List<({OpioidMmeEntry entry, double dailyDose})> _entries = [];

  @override
  void dispose() {
    _doseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final current = kOpioidMmeEntries.firstWhere(
          (e) => e.id == _selectedId,
          orElse: () => kOpioidMmeEntries.first,
        );
        final inputDose = double.tryParse(_doseCtrl.text.trim()) ?? 0.0;
        final singleMme = computeOpioidDailyMme(current, inputDose);
        var totalMme = 0.0;
        if (_entries.isEmpty) {
          totalMme = singleMme;
        } else {
          for (final item in _entries) {
            totalMme += computeOpioidDailyMme(item.entry, item.dailyDose);
          }
        }

        final Color tierColor;
        final String tierLabel;
        if (totalMme >= 90.0) {
          tierColor = t.danger.base;
          tierLabel = it.mmeTierHigh;
        } else if (totalMme >= 50.0) {
          tierColor = t.warning.base;
          tierLabel = it.mmeTierCaution;
        } else {
          tierColor = t.success.base;
          tierLabel = it.mmeTierStandard;
        }

        String labelOf(OpioidMmeEntry e) =>
            it.isZh ? '${e.zhName} (${e.enName})' : e.enName;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.inSheet) ...[
              WorkspaceViewHeader(title: it.toolOpioidMmeTitle),
              const SizedBox(height: 10),
            ],
            Container(
              padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
              decoration: BoxDecoration(
                color: t.danger.soft,
                border: Border(left: BorderSide(color: t.danger.base, width: 3)),
              ),
              child: Text(
                it.mmeWarningText,
                style: TextStyle(
                  color: t.danger.text,
                  fontSize: scale.fontXs,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              it.mmeDrugLabel,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            VlSelect<String>(
              key: const ValueKey('tool-mme-select'),
              value: current.id,
              options: [
                for (final e in kOpioidMmeEntries)
                  VlSelectOption(value: e.id, label: labelOf(e)),
              ],
              onChanged: (v) => setState(() => _selectedId = v),
            ),
            const SizedBox(height: 10),
            Text(
              '${it.mmeDailyDoseLabel} (${current.unit})',
              style: TextStyle(
                color: t.textSecondary,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: VlInput(
                    key: const ValueKey('tool-mme-dose-input'),
                    controller: _doseCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                VlButton(
                  key: const ValueKey('tool-mme-add-btn'),
                  variant: VlButtonVariant.secondary,
                  icon: 'plus',
                  onPressed: () {
                    if (inputDose <= 0) return;
                    setState(() {
                      _entries.add((entry: current, dailyDose: inputDose));
                    });
                  },
                  child: Text(it.mmeAddEntryBtn),
                ),
              ],
            ),
            if (_entries.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < _entries.length; i++) ...[
                      if (i > 0) Container(height: 1, color: t.dividerHairline),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${labelOf(_entries[i].entry)} · ${formatDoseAmount(_entries[i].dailyDose)} ${_entries[i].entry.unit}',
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: scale.fontXs,
                                ),
                              ),
                            ),
                            Text(
                              '${formatDoseAmount(computeOpioidDailyMme(_entries[i].entry, _entries[i].dailyDose))} MME',
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontXs,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            VlIconButton(
                              icon: 'close',
                              size: VlIconButtonSize.sm,
                              onPressed: () =>
                                  setState(() => _entries.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border(
                  left: BorderSide(color: tierColor, width: 3),
                  top: BorderSide(color: t.dividerHairline),
                  right: BorderSide(color: t.dividerHairline),
                  bottom: BorderSide(color: t.dividerHairline),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    it.mmeTotalDailyLabel,
                    style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatDoseAmount(totalMme)} MME / day',
                    key: const ValueKey('tool-mme-result-text'),
                    style: TextStyle(
                      color: tierColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tierLabel,
                    style: TextStyle(
                      color: tierColor,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            VlButton(
              variant: VlButtonVariant.outline,
              size: VlButtonSize.sm,
              block: true,
              icon: 'phone',
              onPressed: () => unawaited(showEmergencyHelpSheet(context)),
              child: Text(
                ctrl.messages.onboardingInventory.emergencyHotlineBtn,
              ),
            ),
            const SizedBox(height: 14),
            FlatSectionHeader(title: it.mmeTableHeader),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < kOpioidMmeEntries.length; i++) ...[
                    if (i > 0) Container(height: 1, color: t.dividerHairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              labelOf(kOpioidMmeEntries[i]),
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontSm,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            kOpioidMmeEntries[i].isTieredMethadone
                                ? '×4 / ×8 / ×10 / ×12'
                                : '×${formatDoseAmount(kOpioidMmeEntries[i].factor)}',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: scale.fontSm,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TinySharpBadge extends StatelessWidget {
  const _TinySharpBadge(this.label, {required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: bg,
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
