import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../i18n/i18n.dart';
import '../../../state/app_scope.dart';
import '../../widgets/flat_ui.dart';

/// Piru-inspired Tools Sidebar Hub (`工具`) built strictly in Valence's
/// sharp-corner, borderless flat-surface design:
/// - Drug-Drug Interaction lookup card (`联用查询`)
/// - All 9 offline pharmacology tool cards
///
/// Tapping any card opens its own `VlPushPage` on mobile (preserving the open
/// sidebar drawer underneath so Back returns straight to Tools) or workspace
/// tab on desktop.
class ToolsHubView extends StatelessWidget {
  const ToolsHubView({
    super.key,
    this.inSidebar = false,
    this.hideHeader = false,
  });

  final bool inSidebar;
  final bool hideHeader;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.locale,
        ctrl.engine,
        ctrl.prefs,
        ctrl.workbench,
      ]),
      builder: (context, _) {
        final it = ctrl.messages.insightsTools;
        final loc = ctrl.locale.locale;
        final wb = ctrl.workbench;
        final ddiCount = ctrl.visibleDdiInteractions.length;

        final tools = <_ToolCardSpec>[
          _ToolCardSpec(
            key: const ValueKey('tool-card-interactions'),
            icon: 'warning',
            accent: t.warning.base,
            title: ctrl.messages.feelings.ddiNavLabel,
            desc: it.toolInteractionsDesc(ddiCount),
            onTap: () => wb.openToolInteractions(loc),
          ),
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
            if (!inSidebar) ...[
              FlatSectionHeader(
                title: it.toolsHubTitle,
                meta: '${tools.length}',
              ),
              const SizedBox(height: 8),
            ],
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

        final safeBottom = MediaQuery.paddingOf(context).bottom;
        return ColoredBox(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!hideHeader) PanelHeader(title: it.toolsHubTitle),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.fromLTRB(
                    scale.panePad,
                    hideHeader ? 0 : 10,
                    scale.panePad,
                    20 + safeBottom,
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
        color: bg,
        padding: EdgeInsets.fromLTRB(
          14,
          compactRow ? 11 : 13,
          14,
          compactRow ? 11 : 13,
        ),
        child: compactRow
            ? Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    color: spec.accent.withValues(alpha: 0.14),
                    child: Center(
                      child: VlIcon(spec.icon, size: 15, color: spec.accent),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          spec.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.isPhone
                                ? scale.fontMd
                                : scale.fontSm,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          spec.desc,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: scale.fontXs,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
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
