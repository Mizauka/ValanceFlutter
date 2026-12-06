import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../i18n/i18n.dart';
import '../../state/package_insert_repository.dart';

/// Displays the reference dosage tiers (Light / Common / Strong / Danger +
/// optional daily maximum & per-route breakdown) for a [DrugRecord].
class DrugDosageTiersCard extends StatelessWidget {
  const DrugDosageTiersCard({
    super.key,
    required this.drug,
    required this.locale,
    required this.msg,
  });

  final DrugRecord drug;
  final VlLocale locale;
  final DrugInsertMessages msg;

  String _fmt(double v, String unit) => '${formatDoseAmount(v)} $unit';

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    final primaryTiers = getDosageTiers(drug);
    final routeMap = drug.routeDosageTiers;
    if (primaryTiers == null && (routeMap == null || routeMap.isEmpty)) {
      return const SizedBox.shrink();
    }

    final rows = <({String routeLabel, DosageTiers tiers})>[];
    if (routeMap != null && routeMap.isNotEmpty) {
      for (final e in routeMap.entries) {
        rows.add((
          routeLabel: getLocalizedRouteLabel(e.key, locale),
          tiers: e.value,
        ));
      }
    } else if (primaryTiers != null) {
      final firstRoute = drug.routes.isNotEmpty
          ? getLocalizedRouteLabel(drug.routes.first.route, locale)
          : msg.tierDefaultRoute;
      rows.add((routeLabel: firstRoute, tiers: primaryTiers));
    }

    final sourceText =
        primaryTiers?.source ??
        rows
            .map((r) => r.tiers.source)
            .whereType<String>()
            .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    final isEstimated = rows.every((r) => r.tiers.estimated);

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
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    msg.dosageTiersTitle,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontSm,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isEstimated)
                  VlPillBadge(
                    label: msg.tierEstimatedBadge,
                    backgroundColor: t.bgChip,
                    textColor: t.textMuted,
                    fontSize: scale.fontXs,
                  )
                else if (sourceText.isNotEmpty)
                  Flexible(
                    child: Text(
                      sourceText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.dividerHairline)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rows.length > 1) ...[
                    Text(
                      rows[i].routeLabel,
                      style: TextStyle(
                        color: t.secondary.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _TierChip(
                        label: msg.tierLight,
                        value: _fmt(rows[i].tiers.light, rows[i].tiers.unit),
                        dotColor: const Color(0xFF16A34A),
                      ),
                      _TierChip(
                        label: msg.tierCommon,
                        value: _fmt(rows[i].tiers.common, rows[i].tiers.unit),
                        dotColor: const Color(0xFF0284C7),
                      ),
                      _TierChip(
                        label: msg.tierStrong,
                        value: _fmt(rows[i].tiers.strong, rows[i].tiers.unit),
                        dotColor: const Color(0xFFD97706),
                      ),
                      _TierChip(
                        label: msg.tierDanger,
                        value: '≥ ${_fmt(rows[i].tiers.danger, rows[i].tiers.unit)}',
                        dotColor: const Color(0xFFDC2626),
                      ),
                      if (rows[i].tiers.maxDaily != null)
                        _TierChip(
                          label: msg.tierMaxDaily,
                          value: _fmt(
                            rows[i].tiers.maxDaily!,
                            rows[i].tiers.unit,
                          ),
                          dotColor: t.secondary.base,
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TierChip extends StatelessWidget {
  const _TierChip({
    required this.label,
    required this.value,
    required this.dotColor,
  });

  final String label;
  final String value;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: t.bgActivity,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$label ',
            style: TextStyle(color: t.textMuted, fontSize: scale.fontXs),
          ),
          Text(
            value,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontSm,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lazily loads and renders the official package insert or harm-reduction
/// monograph for a [DrugRecord] from `valence_drug_data_list/assets/data/inserts/`.
class DrugPackageInsertCard extends StatefulWidget {
  const DrugPackageInsertCard({
    super.key,
    required this.drug,
    required this.msg,
  });

  final DrugRecord drug;
  final DrugInsertMessages msg;

  @override
  State<DrugPackageInsertCard> createState() => _DrugPackageInsertCardState();
}

class _DrugPackageInsertCardState extends State<DrugPackageInsertCard> {
  DrugPackageInsert? _insert;
  bool _loading = false;
  final Set<String> _expandedSections = {'dosage', 'indications', 'harm'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DrugPackageInsertCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drug.drugId != widget.drug.drugId) {
      _load();
    }
  }

  void _load() {
    final cached = PackageInsertRepository.instance.getCached(widget.drug);
    if (cached != null) {
      _insert = cached;
      _loading = false;
      return;
    }
    if (PackageInsertRepository.shardKeyForDrug(widget.drug) == null) {
      _insert = null;
      _loading = false;
      return;
    }
    _insert = null;
    _loading = true;
    final requestedId = widget.drug.drugId;
    unawaited(
      PackageInsertRepository.instance.loadForDrug(widget.drug).then((result) {
        if (!mounted || widget.drug.drugId != requestedId) return;
        setState(() {
          _insert = result;
          _loading = false;
        });
      }),
    );
  }

  Future<void> _openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      // Non-fatal on headless/test platforms without URL launcher handler.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final msg = widget.msg;

    if (PackageInsertRepository.shardKeyForDrug(widget.drug) == null) {
      return const SizedBox.shrink();
    }

    final insert = _insert;
    if (!_loading && (insert == null || !insert.hasContent)) {
      return const SizedBox.shrink();
    }

    final sections = <({String key, String title, String body})>[
      if (insert != null && insert.dosageAndAdministration.isNotEmpty)
        (
          key: 'dosage',
          title: msg.dosageTitle,
          body: insert.dosageAndAdministration,
        ),
      if (insert != null && insert.indications.isNotEmpty)
        (
          key: 'indications',
          title: msg.indicationsTitle,
          body: insert.indications,
        ),
      if (insert != null && insert.harmReductionNotes.isNotEmpty)
        (
          key: 'harm',
          title: msg.harmReductionTitle,
          body: insert.harmReductionNotes,
        ),
      if (insert != null && insert.dosageFormsAndStrengths.isNotEmpty)
        (
          key: 'forms',
          title: msg.formsStrengthsTitle,
          body: insert.dosageFormsAndStrengths,
        ),
      if (insert != null && insert.contraindications.isNotEmpty)
        (
          key: 'contra',
          title: msg.contraindicationsTitle,
          body: insert.contraindications,
        ),
      if (insert != null && insert.warnings.isNotEmpty)
        (key: 'warnings', title: msg.warningsTitle, body: insert.warnings),
      if (insert != null && insert.adverseReactions.isNotEmpty)
        (
          key: 'adverse',
          title: msg.adverseTitle,
          body: insert.adverseReactions,
        ),
      if (insert != null && insert.drugInteractions.isNotEmpty)
        (
          key: 'interactions',
          title: msg.interactionsTitle,
          body: insert.drugInteractions,
        ),
      if (insert != null && insert.overdosage.isNotEmpty)
        (
          key: 'overdosage',
          title: msg.overdosageTitle,
          body: insert.overdosage,
        ),
      if (insert != null && insert.pharmacokinetics.isNotEmpty)
        (key: 'pk', title: msg.pkSummaryTitle, body: insert.pharmacokinetics),
    ];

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
            child: Row(
              children: [
                VlIcon('book', size: 14, color: t.secondary.text),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        msg.insertCardTitle,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: scale.fontSm,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (insert != null && insert.source.isNotEmpty)
                        Text(
                          insert.effectiveDate.isNotEmpty
                              ? '${insert.source} · ${insert.effectiveDate}'
                              : insert.source,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontXs,
                          ),
                        ),
                    ],
                  ),
                ),
                if (insert != null && insert.sourceUrl.isNotEmpty)
                  VlButton(
                    size: VlButtonSize.sm,
                    variant: VlButtonVariant.outline,
                    shape: VlButtonShape.pill,
                    icon: 'external-link',
                    onPressed: () => unawaited(_openUrl(insert.sourceUrl)),
                    child: Text(msg.openOriginalBtn),
                  ),
              ],
            ),
          ),
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                msg.loadingText,
                style: TextStyle(color: t.textMuted, fontSize: scale.fontSm),
              ),
            )
          else if (insert != null) ...[
            if (insert.boxedWarning.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.danger.soft,
                  border: Border.all(color: t.danger.base),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.boxedWarningTitle,
                      style: TextStyle(
                        color: t.danger.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      insert.boxedWarning,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontXs,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final sec in sections)
                    VlFolderSection(
                      key: ValueKey('insert-sec-${widget.drug.drugId}-${sec.key}'),
                      label: sec.title,
                      expanded: _expandedSections.contains(sec.key),
                      onExpandedChanged: (next) => setState(() {
                        if (next) {
                          _expandedSections.add(sec.key);
                        } else {
                          _expandedSections.remove(sec.key);
                        }
                      }),
                      bodyPadding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                      child: SelectableText(
                        sec.body,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontXs,
                          height: 1.55,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.dividerHairline)),
              ),
              child: Text(
                msg.disclaimerFoot,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
