import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import 'drug_insert_section.dart';

class DrugDetailView extends StatefulWidget {
  const DrugDetailView({super.key, required this.drugId});

  final String drugId;

  @override
  State<DrugDetailView> createState() => _DrugDetailViewState();
}

class _DrugDetailViewState extends State<DrugDetailView> {
  bool _confirmDelete = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final dd = msg.drugDetail;
        final loc = ctrl.locale.locale;
        final drug = ctrl.engine.getDrug(widget.drugId);

        if (drug == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                dd.missing,
                style: TextStyle(color: t.textMuted, fontSize: scale.fontMd),
              ),
            ),
          );
        }

        String fmtPhaseH(double? h) {
          if (h == null || !h.isFinite) return '—';
          if (h < 1 / 60) return dd.secUnit((h * 3600).round());
          if (h < 1) return dd.minUnit((h * 60).round());
          return dd.hourUnit(double.parse(h.toStringAsPrecision(3)));
        }

        final modelLabel = dd.models[drug.modelType.id] ?? drug.modelType.id;
        final secondary = getDrugSecondaryName(drug, loc);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: t.secondary.base, width: 2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(width: 5, height: 24, color: t.secondary.base),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: getDrugPrimaryName(drug, loc),
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: scale.isPhone ? 18 : 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  if (secondary.isNotEmpty)
                                    TextSpan(
                                      text: ' · $secondary',
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: scale.isPhone ? 18 : 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: [
                                _PillBadge(
                                  text: drug.source.name.toUpperCase(),
                                  bg: t.primary.soft,
                                  fg: t.primary.text,
                                ),
                                if (drug.groupId.isNotEmpty)
                                  _PillBadge(
                                    text: dd.groupBadge(drug.groupId),
                                    bg: t.secondary.soft,
                                    fg: t.secondary.text,
                                  ),
                                if ((drug.category ?? '').isNotEmpty)
                                  _PillBadge(
                                    text: drug.category!,
                                    bg: t.bgChip,
                                    fg: t.textSecondary,
                                  ),
                                for (final tag in drug.tags)
                                  _PillBadge(
                                    text: '#$tag',
                                    bg: t.secondary.soft,
                                    fg: t.secondary.text,
                                  ),
                                if (isEffectJournalDrug(drug))
                                  _PillBadge(
                                    text: dd.journalBadge,
                                    bg: t.secondary.soft,
                                    fg: t.secondary.text,
                                  ),
                                _PillBadge(
                                  text: modelLabel,
                                  bg: t.bgChip,
                                  fg: t.textSecondary,
                                ),
                                if (drug.allometricWeight)
                                  _PillBadge(
                                    text: dd.allometricBadge,
                                    bg: t.bgChip,
                                    fg: t.textSecondary,
                                  ),
                                if (drug.estimatedPk)
                                  _PillBadge(
                                    text: dd.estimatedBadge,
                                    bg: t.bgChip,
                                    fg: t.textSecondary,
                                  ),
                              ],
                            ),
                            if (drug.aliases.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  for (final al in drug.aliases)
                                    _PillBadge(
                                      text: al,
                                      bg: t.bgActivity,
                                      fg: t.textMuted,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      VlButton(
                        variant: VlButtonVariant.primary,
                        icon: 'plus',
                        onPressed: () => ctrl.workbench.openAddDoseTab(
                          presetDrugId: drug.drugId,
                          locale: loc,
                        ),
                        child: Text(dd.recordBtn),
                      ),
                      if (drug.source == DrugSource.custom) ...[
                        VlButton(
                          variant: VlButtonVariant.secondary,
                          icon: 'edit',
                          onPressed: () => ctrl.workbench.openCustomDrugTab(
                            drug: drug,
                            locale: loc,
                          ),
                          child: Text(dd.editBtn),
                        ),
                        VlButton(
                          variant: VlButtonVariant.danger,
                          icon: 'trash',
                          onPressed: () async {
                            if (!_confirmDelete) {
                              setState(() => _confirmDelete = true);
                              return;
                            }
                            final name = getDrugPrimaryName(drug, loc);
                            await ctrl.engine.deleteDrug(drug.drugId);
                            ctrl.workbench.closeTab('drug:${drug.drugId}');
                            ctrl.toast.show(
                              dd.deletedToast(name),
                              tone: VlToastTone.success,
                            );
                          },
                          child: Text(
                            _confirmDelete ? dd.confirmDelete : dd.deleteBtn,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _InfoSectionCard(
              title: dd.basicSection,
              rows: [
                (dd.idKey, drug.drugId),
                (dd.doseUnitKey, drug.doseUnit),
                (
                  dd.concUnitKey,
                  drug.displayUnit.isNotEmpty ? drug.displayUnit : 'mg/L',
                ),
                if (drug.molecularWeight > 0)
                  (
                    dd.mwKey,
                    '${drug.molecularWeight.toStringAsFixed(2)} g/mol',
                  ),
                (
                  dd.routesKey,
                  drug.routes
                      .map(
                        (r) =>
                            '${getLocalizedRouteLabel(r.route, loc)} (${r.unit})',
                      )
                      .join(' / '),
                ),
                (dd.depotKey, drug.depotModel ? dd.yes : dd.no),
              ],
            ),
            const SizedBox(height: 12),
            DrugDosageTiersCard(
              drug: drug,
              locale: loc,
              msg: msg.drugInsert,
            ),
            const SizedBox(height: 12),
            DrugPackageInsertCard(
              drug: drug,
              msg: msg.drugInsert,
            ),
            const SizedBox(height: 12),
            _InfoSectionCard(
              title: dd.pkSection,
              rows: [
                for (final e in drug.parameters.entries)
                  (
                    dd.params[e.key] ?? e.key,
                    double.parse(e.value.toStringAsPrecision(4)).toString(),
                  ),
              ],
            ),
            if (drug.routeParams != null && drug.routeParams!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RouteGridSection(
                title: dd.routePkSection,
                cards: [
                  for (final entry in drug.routeParams!.entries)
                    (
                      routeTitle: getLocalizedRouteLabel(entry.key, loc),
                      rows: [
                        for (final p in entry.value.entries)
                          (
                            dd.params[p.key] ?? p.key,
                            double.parse(p.value.toStringAsPrecision(4))
                                .toString(),
                          ),
                      ],
                    ),
                ],
              ),
            ],
            if (drug.durationPhases != null &&
                drug.durationPhases!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RouteGridSection(
                title: dd.durationSection,
                cards: [
                  for (final entry in drug.durationPhases!.entries)
                    (
                      routeTitle: getLocalizedRouteLabel(entry.key, loc),
                      rows: [
                        if (entry.value.onsetH != null)
                          (dd.phaseOnset, fmtPhaseH(entry.value.onsetH)),
                        if (entry.value.comeupH != null)
                          (dd.phaseComeup, fmtPhaseH(entry.value.comeupH)),
                        if (entry.value.peakH != null)
                          (dd.phasePeak, fmtPhaseH(entry.value.peakH)),
                        if (entry.value.offsetH != null)
                          (dd.phaseOffset, fmtPhaseH(entry.value.offsetH)),
                        if (entry.value.afterH != null)
                          (dd.phaseAfter, fmtPhaseH(entry.value.afterH)),
                        if (entry.value.totalH != null)
                          (dd.phaseTotal, fmtPhaseH(entry.value.totalH)),
                      ],
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.bgActivity,
                border: Border.all(color: t.dividerHairline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dd.sourceTitle,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontXs,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          switch (drug.source) {
                            DrugSource.hrt => dd.sourceHrt,
                            DrugSource.journal => dd.sourceJournal,
                            DrugSource.custom =>
                              isEffectJournalDrug(drug)
                                  ? dd.sourceCustomWithEffect
                                  : dd.sourceCustomPkOnly,
                          },
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: scale.fontXs,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  VlButton(
                    size: VlButtonSize.md,
                    variant: VlButtonVariant.neutral,
                    icon: 'book',
                    onPressed: () => ctrl.workbench.openCreditsTab(loc),
                    child: Text(dd.creditsBtn),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final scale = context.vlScale;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: scale.isPhone ? 16 : 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InfoSectionCard extends StatelessWidget {
  const _InfoSectionCard({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: t.bgActivity,
            child: Text(
              title,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final (k, v) in rows)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.dividerHairline)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      k,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontSm,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      v,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontSm,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RouteGridSection extends StatelessWidget {
  const _RouteGridSection({required this.title, required this.cards});

  final String title;
  final List<({String routeTitle, List<(String, String)> rows})> cards;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: t.bgActivity,
            child: Text(
              title,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final card in cards) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.bgActivity,
                      border: Border.all(color: t.dividerHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.routeTitle,
                          style: TextStyle(
                            color: t.secondary.text,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final (k, v) in card.rows)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  k,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: scale.fontXs,
                                  ),
                                ),
                                Text(
                                  v,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: scale.fontXs,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
