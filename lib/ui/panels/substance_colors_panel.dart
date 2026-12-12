import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/i18n.dart';
import '../../state/app_scope.dart';
import '../../state/substance_colors_store.dart';
import '../widgets/custom_drug_sets_panel.dart';
import '../widgets/flat_ui.dart';

class _UsedSubstanceItem {
  const _UsedSubstanceItem({
    required this.key,
    required this.primaryName,
    required this.secondaryName,
    required this.hexColor,
  });

  final String key;
  final String primaryName;
  final String secondaryName;
  final String hexColor;
}

/// Collects distinct substance color keys present in the user's logged doses.
List<String> collectUsedSubstanceColorKeys(ValenceAppController ctrl) {
  final keys = <String>{};
  for (final dose in ctrl.engine.doses) {
    final drug = ctrl.engine.getDrug(dose.drugId);
    final key = drug != null
        ? resolveSubstanceColorKey(drug: drug)
        : resolveSubstanceColorKey(drugId: dose.drugId, name: dose.drugName);
    keys.add(key);
  }
  return keys.toList(growable: false);
}

class SubstanceColorsPanel extends StatelessWidget {
  const SubstanceColorsPanel({super.key, this.hideHeader = false});

  final bool hideHeader;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.engine, ctrl.colors, ctrl.locale]),
      builder: (context, _) {
        final msg = ctrl.messages.colorsPanel;
        final loc = ctrl.locale.locale;
        final allDrugs = ctrl.engine.allDrugs;
        final grouped = <String, ({String primary, String secondary})>{};

        for (final dose in ctrl.engine.doses) {
          final drug = ctrl.engine.getDrug(dose.drugId);
          final key = drug != null
              ? resolveSubstanceColorKey(drug: drug)
              : resolveSubstanceColorKey(
                  drugId: dose.drugId,
                  name: dose.drugName,
                );
          if (grouped.containsKey(key)) continue;
          var parent = drug;
          if (drug != null && drug.groupId.isNotEmpty) {
            for (final candidate in allDrugs) {
              if (candidate.groupId == drug.groupId && !candidate.depotModel) {
                parent = candidate;
                break;
              }
            }
          }
          grouped[key] = (
            primary: parent != null
                ? getDrugPrimaryName(parent, loc)
                : (dose.drugName.isNotEmpty ? dose.drugName : key),
            secondary: parent != null ? getDrugSecondaryName(parent, loc) : '',
          );
        }

        final used = [
          for (final entry in grouped.entries)
            _UsedSubstanceItem(
              key: entry.key,
              primaryName: entry.value.primary,
              secondaryName: entry.value.secondary,
              hexColor: ctrl.colors.getSubstanceColor(entry.key),
            ),
        ];

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!hideHeader)
                PanelHeader(
                  title: msg.title,
                  action: used.isNotEmpty
                      ? VlButton(
                          size: VlButtonSize.md,
                          variant: VlButtonVariant.secondary,
                          shape: VlButtonShape.pill,
                          icon: 'sparkles',
                          onPressed: () => ctrl.colors.randomizeAllColors([
                            for (final u in used) u.key,
                          ]),
                          child: Text(msg.shuffleAll),
                        )
                      : null,
                ),
              Expanded(
                flex: 6,
                child: used.isEmpty
                    ? Center(
                        child: VlEmptyState(
                          compact: true,
                          shape: M3ShapeName.clover4,
                          icon: 'palette',
                          title: msg.emptyTitle,
                          ctaLabel: msg.logDoseBtn,
                          ctaIcon: 'plus',
                          onAction: () =>
                              ctrl.workbench.openAddDoseTab(locale: loc),
                        ),
                      )
                    : VlScrollArea(
                        padding: EdgeInsets.fromLTRB(
                          scale.panePad,
                          0,
                          scale.panePad,
                          scale.isPhone
                              ? scale.panePad +
                                    MediaQuery.paddingOf(context).bottom +
                                    16
                              : scale.panePad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final item in used)
                              Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                color: t.bgActivity,
                                child: IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 4,
                                        color: hexToColor(item.hexColor),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      item.primaryName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: t.textPrimary,
                                                        fontSize: scale.fontMd,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                    if (item
                                                        .secondaryName
                                                        .isNotEmpty)
                                                      Text(
                                                        item.secondaryName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: t.textMuted,
                                                          fontSize:
                                                              scale.fontXs,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              VlButton(
                                                size: VlButtonSize.md,
                                                variant:
                                                    VlButtonVariant.outline,
                                                shape: VlButtonShape.pill,
                                                tooltip: msg.chooseColorTitle,
                                                onPressed: () =>
                                                    openSubstanceColorDialog(
                                                      context: context,
                                                      ctrl: ctrl,
                                                      substanceKey: item.key,
                                                      substanceTitle:
                                                          item.primaryName,
                                                    ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      width: 11,
                                                      height: 11,
                                                      decoration: BoxDecoration(
                                                        color: hexToColor(
                                                          item.hexColor,
                                                        ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      item.hexColor,
                                                      style: TextStyle(
                                                        fontSize: scale.fontSm,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontFeatures: const [
                                                          FontFeature.tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              VlIconButton(
                                                icon: 'refresh',
                                                size: VlIconButtonSize.md,
                                                onPressed: () => ctrl.colors
                                                    .randomizeSubstanceColor(
                                                      item.key,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              Container(height: 1, color: t.dividerHairline),
              Expanded(
                flex: 4,
                child: VlScrollArea(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    10,
                    scale.panePad,
                    scale.isPhone
                        ? scale.panePad +
                              MediaQuery.paddingOf(context).bottom +
                              16
                        : scale.panePad,
                  ),
                  child: CustomDrugSetsPanel(ctrl: ctrl),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> openSubstanceColorDialog({
  required BuildContext context,
  required ValenceAppController ctrl,
  required String substanceKey,
  required String substanceTitle,
}) async {
  final msg = ctrl.messages.colorsPanel;
  final title = substanceTitle.isNotEmpty
      ? '${msg.dialogTitlePrefix} · $substanceTitle'
      : msg.dialogTitleDefault;

  await showVlDialog<void>(
    context: context,
    title: title,
    maxWidth: 460,
    builder: (_) => _SubstanceColorDialogBody(
      ctrl: ctrl,
      substanceKey: substanceKey,
    ),
  );
}

class _SubstanceColorDialogBody extends StatefulWidget {
  const _SubstanceColorDialogBody({
    required this.ctrl,
    required this.substanceKey,
  });

  final ValenceAppController ctrl;
  final String substanceKey;

  @override
  State<_SubstanceColorDialogBody> createState() =>
      _SubstanceColorDialogBodyState();
}

class _SubstanceColorDialogBodyState extends State<_SubstanceColorDialogBody> {
  String _search = '';
  late final TextEditingController _hexCtrl;

  @override
  void initState() {
    super.initState();
    _hexCtrl = TextEditingController(
      text: widget.ctrl.colors.getSubstanceColor(widget.substanceKey),
    );
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final ctrl = widget.ctrl;
    final substanceKey = widget.substanceKey;
    final msg = ctrl.messages.colorsPanel;
    final clinical = ctrl.messages.clinical;
    final activeHex = ctrl.colors.getSubstanceColor(substanceKey);
    final q = _search.trim().toLowerCase();

    final filteredFamilies = kColorPaletteFamilies
        .map((fam) {
          if (q.isEmpty) return fam;
          return ColorPaletteFamily(
            id: fam.id,
            zh: fam.zh,
            en: fam.en,
            swatches: fam.swatches
                .where(
                  (sw) =>
                      sw.zh.toLowerCase().contains(q) ||
                      sw.en.toLowerCase().contains(q) ||
                      sw.familyZh.toLowerCase().contains(q) ||
                      sw.familyEn.toLowerCase().contains(q) ||
                      sw.hex.toLowerCase().contains(q),
                )
                .toList(),
          );
        })
        .where((f) => f.swatches.isNotEmpty)
        .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VlInput(
          value: _search,
          shape: VlInputShape.pill,
          prefixIcon: 'search',
          clearable: true,
          placeholder: msg.searchPlaceholder,
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 10),
        Container(
          height: 310,
          decoration: BoxDecoration(
            color: t.bgBase,
            border: Border.all(color: t.dividerHairline),
          ),
          child: filteredFamilies.isEmpty
              ? Center(
                  child: Text(
                    msg.noMatches,
                    style: TextStyle(color: t.textMuted, fontSize: 18),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final fam in filteredFamilies) ...[
                        Row(
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                clinical.pickZhOrEn(
                                  zh: fam.zh,
                                  en: fam.en,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Row(
                                children: [
                                  for (
                                    var i = 0;
                                    i < fam.swatches.length;
                                    i++
                                  ) ...[
                                    if (i > 0) const SizedBox(width: 3),
                                    Expanded(
                                      child: Tooltip(
                                        message:
                                            '${clinical.pickZhOrEn(zh: fam.swatches[i].zh, en: fam.swatches[i].en)} (${fam.swatches[i].hex})',
                                        child: GestureDetector(
                                          onTap: () {
                                            ctrl.colors.setSubstanceColor(
                                              substanceKey,
                                              fam.swatches[i].hex,
                                            );
                                            _hexCtrl.text = fam.swatches[i].hex;
                                            setState(() {});
                                          },
                                          child: Container(
                                            height: 24,
                                            decoration: BoxDecoration(
                                              color: hexToColor(
                                                fam.swatches[i].hex,
                                              ),
                                              border: Border.all(
                                                color:
                                                    activeHex ==
                                                        fam.swatches[i].hex
                                                    ? t.textPrimary
                                                    : Colors.transparent,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: hexToColor(activeHex),
                border: Border.all(color: t.dividerStrong),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: VlInput(
                controller: _hexCtrl,
                placeholder: '#6A8CAF',
                onChanged: (val) {
                  final trimmed = val.trim();
                  final clean = trimmed.startsWith('#')
                      ? trimmed
                      : '#$trimmed';
                  if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(clean)) {
                    ctrl.colors.setSubstanceColor(substanceKey, clean);
                    setState(() {});
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            VlButton(
              size: VlButtonSize.md,
              variant: VlButtonVariant.secondary,
              icon: 'refresh',
              onPressed: () {
                final next = ctrl.colors.randomizeSubstanceColor(
                  substanceKey,
                );
                _hexCtrl.text = next;
                setState(() {});
              },
              child: Text(msg.randomBtn),
            ),
          ],
        ),
      ],
    );
  }
}
