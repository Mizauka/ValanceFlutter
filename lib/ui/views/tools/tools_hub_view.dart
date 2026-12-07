import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../widgets/flat_ui.dart';

/// Piru-inspired Tools Hub (`工具`) built strictly in Valence's sharp-corner
/// component library design:
/// - Medication Inventory shortcut card at top
/// - 2-column sharp-corner grid of all 9 offline pharmacology tools
class ToolsHubView extends StatelessWidget {
  const ToolsHubView({super.key, this.inSidebar = false});

  final bool inSidebar;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.locale,
        ctrl.inventory,
        ctrl.workbench,
      ]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final oi = ctrl.messages.onboardingInventory;
        final loc = ctrl.locale.locale;
        final wb = ctrl.workbench;
        final invTotal = ctrl.inventory.items.length;
        final invLow = ctrl.inventory.lowStockItems.length;

        final tools = <_ToolCardSpec>[
          _ToolCardSpec(
            key: const ValueKey('tool-card-pillbox'),
            icon: 'search',
            accent: t.primary.base,
            title: it.toolPillboxTitle,
            desc: it.toolPillboxDesc,
            onTap: () => wb.openToolPillbox(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-halflife'),
            icon: 'clock',
            accent: t.secondary.base,
            title: it.toolHalfLifeTitle,
            desc: it.toolHalfLifeDesc,
            onTap: () => wb.openToolHalfLife(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-steadystate'),
            icon: 'curve',
            accent: t.info.base,
            title: it.toolSteadyStateTitle,
            desc: it.toolSteadyStateDesc,
            onTap: () => wb.openToolSteadyState(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-injection'),
            icon: 'flask',
            accent: t.primary.base,
            title: it.toolInjectionTitle,
            desc: it.toolInjectionDesc,
            onTap: () => wb.openToolInjection(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-pharmacology'),
            icon: 'pill',
            accent: t.secondary.base,
            title: it.toolPharmSearchTitle,
            desc: it.toolPharmSearchDesc,
            onTap: () => wb.openToolPharmacologySearch(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-receptor'),
            icon: 'biotech',
            accent: t.info.base,
            title: it.toolReceptorSearchTitle,
            desc: it.toolReceptorSearchDesc,
            onTap: () => wb.openToolReceptorSearch(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-diazepam'),
            icon: 'moon',
            accent: t.warning.base,
            title: it.toolDiazepamTitle,
            desc: it.toolDiazepamDesc,
            onTap: () => wb.openToolDiazepamEq(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-mme'),
            icon: 'warning',
            accent: t.danger.base,
            title: it.toolOpioidMmeTitle,
            desc: it.toolOpioidMmeDesc,
            onTap: () => wb.openToolOpioidMme(loc),
          ),
          _ToolCardSpec(
            key: const ValueKey('tool-card-solution'),
            icon: 'sliders',
            accent: t.success.base,
            title: it.toolSolutionTitle,
            desc: it.toolSolutionDesc,
            onTap: () => wb.openToolSolutionCalc(loc),
          ),
        ];

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Medication Inventory prominent sharp card
            GestureDetector(
              key: const ValueKey('tools-open-inventory-card'),
              behavior: HitTestBehavior.opaque,
              onTap: () => wb.openInventoryPage(loc),
              child: Container(
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
                decoration: BoxDecoration(
                  color: inSidebar ? t.bgActivity : t.bgSurface,
                  border: Border(
                    left: BorderSide(
                      color: invLow > 0 ? t.warning.base : t.primary.base,
                      width: 3,
                    ),
                    top: BorderSide(color: t.dividerHairline),
                    right: BorderSide(color: t.dividerHairline),
                    bottom: BorderSide(color: t.dividerHairline),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      color: (invLow > 0 ? t.warning.base : t.primary.base)
                          .withValues(alpha: 0.14),
                      child: Center(
                        child: VlIcon(
                          'archive',
                          size: 16,
                          color: invLow > 0 ? t.warning.text : t.primary.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            oi.inventoryTitle,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontMd,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            it.inventoryShortcutDesc(invTotal, invLow),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: invLow > 0
                                  ? t.warning.text
                                  : t.textSecondary,
                              fontSize: scale.fontXs,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    VlIcon('chevron-right', size: 13, color: t.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FlatSectionHeader(
              title: it.toolsHubTitle,
              meta: '${tools.length}',
            ),
            const SizedBox(height: 8),
            if (inSidebar)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < tools.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _SharpToolCard(
                      spec: tools[i],
                      bg: t.bgActivity,
                      compactRow: true,
                    ),
                  ],
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < tools.length; i += 2) ...[
                    if (i > 0) const SizedBox(height: 8),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _SharpToolCard(
                              spec: tools[i],
                              bg: t.bgSurface,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: i + 1 < tools.length
                                ? _SharpToolCard(
                                    spec: tools[i + 1],
                                    bg: t.bgSurface,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
          ],
        );

        if (!inSidebar) return content;

        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(title: it.toolsHubTitle),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    10,
                    scale.panePad,
                    20,
                  ),
                  child: content,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ToolCardSpec {
  const _ToolCardSpec({
    required this.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.desc,
    required this.onTap,
  });

  final Key key;
  final String icon;
  final Color accent;
  final String title;
  final String desc;
  final VoidCallback onTap;
}

class _SharpToolCard extends StatelessWidget {
  const _SharpToolCard({
    required this.spec,
    required this.bg,
    this.compactRow = false,
  });

  final _ToolCardSpec spec;
  final Color bg;
  final bool compactRow;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      key: spec.key,
      behavior: HitTestBehavior.opaque,
      onTap: spec.onTap,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          12,
          compactRow ? 10 : 12,
          12,
          compactRow ? 10 : 12,
        ),
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            left: BorderSide(color: spec.accent, width: 3),
            top: BorderSide(color: t.dividerHairline),
            right: BorderSide(color: t.dividerHairline),
            bottom: BorderSide(color: t.dividerHairline),
          ),
        ),
        child: compactRow
            ? Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    color: spec.accent.withValues(alpha: 0.14),
                    child: Center(
                      child: VlIcon(spec.icon, size: 14, color: spec.accent),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          spec.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.fontSm,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          spec.desc,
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
                  VlIcon('chevron-right', size: 12, color: t.textMuted),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        color: spec.accent.withValues(alpha: 0.14),
                        child: Center(
                          child: VlIcon(spec.icon, size: 15, color: spec.accent),
                        ),
                      ),
                      const Spacer(),
                      VlIcon('chevron-right', size: 12, color: t.textMuted),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    spec.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontBase,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    spec.desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: scale.fontXs,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
