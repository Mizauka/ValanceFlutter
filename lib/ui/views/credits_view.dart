import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../i18n/messages.dart';
import '../../state/app_scope.dart';
import '../widgets/flat_ui.dart';

class CreditsView extends StatelessWidget {
  const CreditsView({super.key, this.inSheet = false, this.inSidebar = false});

  final bool inSheet;
  final bool inSidebar;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: ctrl.locale,
      builder: (context, _) {
        final c = ctrl.messages.credits;

        final content = Padding(
          padding: inSidebar
              ? EdgeInsets.fromLTRB(
                  scale.panePad,
                  0,
                  scale.panePad,
                  scale.isPhone ? 120 : 24,
                )
              : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!inSheet && !inSidebar) ...[
                WorkspaceViewHeader(title: c.title, badge: c.badge),
                const SizedBox(height: 14),
              ],
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.bgActivity,
                  border: Border(
                    left: BorderSide(color: t.primary.base, width: 3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VlIcon('heart', size: 15, color: t.primary.base),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.intro,
                        style: TextStyle(
                          color: t.textSecondary,
                          fontSize: scale.fontSm,
                          height: 1.55,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _CreditsSectionTitle(
                title: c.sectionPharm,
                barColor: t.primary.base,
              ),
              const SizedBox(height: 8),
              for (final item in c.pharmacologicSources) ...[
                _CreditCard(
                  entry: item,
                  secondary: false,
                  visitLabel: c.visitBtn,
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              _CreditsSectionTitle(
                title: c.sectionOss,
                barColor: t.secondary.base,
              ),
              const SizedBox(height: 8),
              for (final item in c.openSourcePackages) ...[
                _CreditCard(
                  entry: item,
                  secondary: true,
                  visitLabel: c.visitBtn,
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.bgActivity,
                  border: Border.all(color: t.dividerHairline),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VlIcon('info', size: 14, color: t.secondary.text),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.disclaimer,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: scale.fontXs,
                          height: 1.55,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        if (!inSidebar) return content;

        return Container(
          color: t.bgSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeader(title: c.title),
              Expanded(
                child: VlScrollArea(
                  padding: EdgeInsets.only(
                    bottom: scale.isPhone
                        ? MediaQuery.paddingOf(context).bottom + 16
                        : 0,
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

class _CreditsSectionTitle extends StatelessWidget {
  const _CreditsSectionTitle({required this.title, required this.barColor});

  final String title;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Row(
      children: [
        Container(width: 4, height: 14, color: barColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: scale.fontMd,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _CreditCard extends StatelessWidget {
  const _CreditCard({
    required this.entry,
    required this.secondary,
    required this.visitLabel,
  });

  final CreditEntryText entry;
  final bool secondary;
  final String visitLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border.all(color: t.dividerHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontMd,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      entry.subtitle,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: scale.fontXs,
                      ),
                    ),
                  ],
                ),
              ),
              if (entry.url != null) ...[
                const SizedBox(width: 8),
                VlButton(
                  size: VlButtonSize.xs,
                  variant: VlButtonVariant.neutral,
                  shape: VlButtonShape.pill,
                  iconRight: 'external-link',
                  onPressed: () async {
                    final uri = Uri.tryParse(entry.url!);
                    if (uri != null) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                  child: Text(visitLabel),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            entry.description,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: scale.fontXs,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final tag in entry.tags)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: secondary ? t.secondary.soft : t.primary.soft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tag,
                    style: TextStyle(
                      color: secondary ? t.secondary.text : t.primary.text,
                      fontSize: scale.isPhone ? 16 : 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
