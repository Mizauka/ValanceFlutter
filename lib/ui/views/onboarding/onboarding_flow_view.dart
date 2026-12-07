import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../../engine/index.dart' show JournalGroup;
import '../../../i18n/i18n.dart';
import '../../../state/app_preferences_store.dart';
import '../../../state/app_scope.dart';
import '../../widgets/emergency_help_sheet.dart';
import '../../widgets/journal_library_settings.dart';

/// Full-screen, sharp-corner first-launch & version-upgrade setup wizard:
/// 1. General Disclaimer (full-screen, mandatory before entering the app)
/// 2. Theme & Appearance (language, light/dark/system, accent, palette)
/// 3. Usage Focus / Tendency (HRT / Daily Meds / Comprehensive)
/// 4. Feature Toggles (home style, timeline cards, effect/tolerance, auto-deduct)
/// 5. Substance Libraries (per-library disclaimer confirmation before enabling)
class OnboardingFlowView extends StatefulWidget {
  const OnboardingFlowView({super.key});

  @override
  State<OnboardingFlowView> createState() => _OnboardingFlowViewState();
}

class _OnboardingFlowViewState extends State<OnboardingFlowView> {
  static const int _totalSteps = 5;
  int _step = 0;
  int _direction = 1;
  bool _loadingLibrary = false;

  void _goToStep(int next) {
    final clamped = next.clamp(0, _totalSteps - 1);
    if (clamped == _step) return;
    setState(() {
      _direction = clamped > _step ? 1 : -1;
      _step = clamped;
    });
  }

  Future<void> _showCoreLibraryDisclaimer(
    BuildContext context,
    ValenceAppController ctrl,
  ) async {
    final oi = ctrl.messages.onboardingInventory;
    await showVlDialog<void>(
      context: context,
      title: oi.coreLibraryTitle,
      description: oi.coreLibrarySubtitle,
      tone: VlDialogTone.primary,
      maxWidth: 500,
      builder: (dlgCtx) {
        final t = dlgCtx.vl;
        final scale = dlgCtx.vlScale;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (
                var i = 0;
                i < oi.coreLibraryDisclaimerPoints.length;
                i++
              ) ...[
                if (i > 0) const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    border: Border(
                      left: BorderSide(color: t.primary.base, width: 3),
                    ),
                  ),
                  child: Text(
                    oi.coreLibraryDisclaimerPoints[i],
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontSm,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
      footerBuilder: (dlgCtx) => VlButton(
        variant: VlButtonVariant.primary,
        onPressed: () => Navigator.of(dlgCtx).pop(),
        child: Text(ctrl.messages.disclaimer.generalCloseBtn),
      ),
    );
  }

  Future<void> _toggleJournalGroup(
    BuildContext context,
    ValenceAppController ctrl,
    JournalGroup group,
    bool nextValue,
  ) async {
    if (_loadingLibrary) return;
    if (!nextValue) {
      ctrl.prefs.setJournalGroupEnabled(group, false);
      return;
    }
    // Always display this specific substance library's disclaimer BEFORE
    // enabling it during onboarding.
    final accepted = await confirmJournalGroupDisclaimer(
      context,
      ctrl,
      group,
    );
    if (!accepted || !mounted) return;
    setState(() => _loadingLibrary = true);
    try {
      final loaded = await ctrl.engine.ensureJournalGroupLoaded(group);
      if (!loaded) {
        if (mounted) {
          ctrl.toast.show(
            ctrl.messages.errors.unknownError,
            tone: VlToastTone.error,
          );
        }
        return;
      }
      ctrl.prefs.setJournalGroupEnabled(group, true);
    } finally {
      if (mounted) setState(() => _loadingLibrary = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ctrl.locale,
        ctrl.theme,
        ctrl.prefs,
      ]),
      builder: (context, _) {
        final msg = ctrl.messages;
        final oi = msg.onboardingInventory;
        final stepTitles = [
          oi.stepDisclaimerTitle,
          oi.stepThemeTitle,
          oi.stepFocusTitle,
          oi.stepFeaturesTitle,
          oi.stepLibrariesTitle,
        ];
        final safePad = MediaQuery.paddingOf(context);
        final isCompact = MediaQuery.sizeOf(context).width < 640;
        final horizontalPad = isCompact ? 16.0 : 28.0;

        return ColoredBox(
          key: const ValueKey('valence-onboarding-flow'),
          color: t.bgBase,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top sharp step header
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      safePad.top + 14,
                      horizontalPad,
                      12,
                    ),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border(
                        bottom: BorderSide(color: t.dividerHairline),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              color: t.primary.base,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'VALENCE · ${oi.onboardingBrandTag}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: scale.fontXs,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              oi.stepCounter(_step + 1, _totalSteps),
                              style: TextStyle(
                                color: t.primary.text,
                                fontSize: scale.fontXs,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          stepTitles[_step],
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: scale.isPhone ? 20 : 22,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (var i = 0; i < _totalSteps; i++) ...[
                              if (i > 0) const SizedBox(width: 4),
                              Expanded(
                                child: Container(
                                  height: 3,
                                  color: i <= _step
                                      ? t.primary.base
                                      : t.dividerHairline,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Step content
                  Expanded(
                    child: VlTransitionSwitcher(
                      activeKey: 'onboarding-step-$_step',
                      direction: _direction,
                      preset: VlTransitionPreset.slideFadeH,
                      child: VlScrollArea(
                        key: ValueKey('onboarding-scroll-$_step'),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          16,
                          horizontalPad,
                          24,
                        ),
                        child: switch (_step) {
                          0 => _buildDisclaimerStep(context, ctrl),
                          1 => _buildThemeStep(context, ctrl),
                          2 => _buildFocusStep(context, ctrl),
                          3 => _buildFeaturesStep(context, ctrl),
                          _ => _buildLibrariesStep(context, ctrl),
                        },
                      ),
                    ),
                  ),

                  // Bottom sharp navigation bar
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      12,
                      horizontalPad,
                      safePad.bottom + 14,
                    ),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      border: Border(
                        top: BorderSide(color: t.dividerHairline),
                      ),
                    ),
                    child: _buildFooterActions(context, ctrl),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFooterActions(
    BuildContext context,
    ValenceAppController ctrl,
  ) {
    final msg = ctrl.messages;
    final oi = msg.onboardingInventory;

    if (_step == 0) {
      return VlButton(
        key: const ValueKey('onboarding-accept-disclaimer-btn'),
        variant: VlButtonVariant.primary,
        size: VlButtonSize.lg,
        block: true,
        icon: 'check',
        onPressed: () {
          ctrl.prefs.acceptDisclaimer();
          _goToStep(1);
        },
        child: Text(msg.disclaimer.generalAcceptBtn),
      );
    }

    return Row(
      children: [
        VlButton(
          key: const ValueKey('onboarding-back-btn'),
          variant: VlButtonVariant.neutral,
          size: VlButtonSize.md,
          icon: 'chevron-left',
          onPressed: () => _goToStep(_step - 1),
          child: Text(oi.backBtn),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _step < _totalSteps - 1
              ? VlButton(
                  key: const ValueKey('onboarding-next-btn'),
                  variant: VlButtonVariant.primary,
                  size: VlButtonSize.md,
                  block: true,
                  onPressed: () => _goToStep(_step + 1),
                  child: Text(oi.nextBtn),
                )
              : VlButton(
                  key: const ValueKey('onboarding-finish-btn'),
                  variant: VlButtonVariant.primary,
                  size: VlButtonSize.md,
                  block: true,
                  icon: 'check',
                  disabled: _loadingLibrary,
                  onPressed: ctrl.prefs.completeOnboarding,
                  child: Text(oi.finishBtn),
                ),
        ),
      ],
    );
  }

  Widget _buildDisclaimerStep(
    BuildContext context,
    ValenceAppController ctrl,
  ) {
    final t = context.vl;
    final scale = context.vlScale;
    final dMsg = ctrl.messages.disclaimer;
    final oi = ctrl.messages.onboardingInventory;

    return Column(
      key: const ValueKey('onboarding-step-disclaimer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Language quick-switch on Step 1 so non-Chinese users can switch immediately
        Row(
          children: [
            Expanded(
              child: Text(
                dMsg.generalSubtitle,
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: scale.fontBase,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        VlSelect<VlLocalePreference>(
          key: const ValueKey('onboarding-step1-locale-select'),
          value: ctrl.locale.preference,
          options: [
            for (final o in ctrl.locale.localeOptions)
              VlSelectOption(value: o.value, label: o.label),
          ],
          onChanged: ctrl.locale.setLocale,
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < dMsg.generalPoints.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Container(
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
            child: Text(
              dMsg.generalPoints[i],
              style: TextStyle(
                color: t.textPrimary,
                fontSize: scale.fontSm,
                height: 1.55,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        VlButton(
          variant: VlButtonVariant.outline,
          size: VlButtonSize.md,
          block: true,
          icon: 'phone',
          onPressed: () => unawaited(showEmergencyHelpSheet(context)),
          child: Text(oi.emergencyHotlineBtn),
        ),
      ],
    );
  }

  Widget _buildThemeStep(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final scale = context.vlScale;
    final sMsg = ctrl.messages.settings;
    final oi = ctrl.messages.onboardingInventory;

    return Column(
      key: const ValueKey('onboarding-step-theme'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          oi.themeSubtitle,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        _SectionLabel(sMsg.themeModeLabel),
        VlSegmentedControl<VlThemePreference>(
          key: const ValueKey('onboarding-theme-mode-seg'),
          value: ctrl.theme.themePreference,
          variant: VlSegmentVariant.morphGrid,
          columns: 3,
          options: [
            VlSegmentOption(
              value: VlThemePreference.system,
              label: sMsg.themeSystem,
            ),
            VlSegmentOption(
              value: VlThemePreference.light,
              label: sMsg.themeLight,
            ),
            VlSegmentOption(
              value: VlThemePreference.dark,
              label: sMsg.themeDark,
            ),
          ],
          onSelectWithOrigin: (pref, origin) =>
              ctrl.theme.setThemePreference(pref, origin: origin),
          onChanged: (_) {},
        ),
        const SizedBox(height: 16),
        _SectionLabel(sMsg.accentSwapLabel),
        VlSegmentedControl<VlAccentScheme>(
          key: const ValueKey('onboarding-accent-swap-seg'),
          value: ctrl.theme.accentScheme,
          variant: VlSegmentVariant.morphGrid,
          columns: 2,
          options: [
            VlSegmentOption(
              value: VlAccentScheme.standard,
              label: sMsg.accentDefault,
            ),
            VlSegmentOption(
              value: VlAccentScheme.swapped,
              label: sMsg.accentSwapped,
            ),
          ],
          onSelectWithOrigin: (acc, origin) =>
              ctrl.theme.setAccentScheme(acc, origin: origin),
          onChanged: (_) {},
        ),
        const SizedBox(height: 16),
        _SectionLabel(oi.paletteSectionLabel),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: t.bgSurface,
            border: Border.all(color: t.dividerHairline),
          ),
          child: VlPalettePicker(
            themeController: ctrl.theme,
            locale: ctrl.locale.locale,
            compact: true,
          ),
        ),
      ],
    );
  }

  Widget _buildFocusStep(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final scale = context.vlScale;
    final oi = ctrl.messages.onboardingInventory;
    final rp = ctrl.messages.rightPanel;
    final current = ctrl.prefs.usageFocus;

    return Column(
      key: const ValueKey('onboarding-step-focus'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          oi.focusSubtitle,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        _FocusOptionCard(
          key: const ValueKey('onboarding-focus-hrt'),
          icon: 'curve',
          title: oi.focusHrtTitle,
          description: oi.focusHrtDesc,
          selected: current == UsageFocus.hrt,
          accentColor: t.primary.base,
          onTap: () => ctrl.prefs.setUsageFocus(UsageFocus.hrt),
        ),
        const SizedBox(height: 10),
        _FocusOptionCard(
          key: const ValueKey('onboarding-focus-medication'),
          icon: 'pill',
          title: oi.focusMedicationTitle,
          description: oi.focusMedicationDesc,
          selected: current == UsageFocus.medication,
          accentColor: t.secondary.base,
          onTap: () => ctrl.prefs.setUsageFocus(UsageFocus.medication),
        ),
        const SizedBox(height: 10),
        _FocusOptionCard(
          key: const ValueKey('onboarding-focus-comprehensive'),
          icon: 'sparkles',
          title: oi.focusComprehensiveTitle,
          description: oi.focusComprehensiveDesc,
          selected: current == UsageFocus.comprehensive,
          accentColor: t.info.base,
          onTap: () => ctrl.prefs.setUsageFocus(UsageFocus.comprehensive),
        ),
        if (current == UsageFocus.hrt) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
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
              children: [
                _SectionLabel(oi.hrtSubModeLabel),
                VlSegmentedControl<HrtTargetMode>(
                  value: ctrl.prefs.hrtTargetMode,
                  variant: VlSegmentVariant.morphGrid,
                  columns: 3,
                  options: [
                    VlSegmentOption(
                      value: HrtTargetMode.feminizing,
                      label: rp.hrtModeFeminizing,
                    ),
                    VlSegmentOption(
                      value: HrtTargetMode.masculinizing,
                      label: rp.hrtModeMasculinizing,
                    ),
                    VlSegmentOption(
                      value: HrtTargetMode.none,
                      label: rp.hrtModeNone,
                    ),
                  ],
                  onChanged: ctrl.prefs.setHrtTargetMode,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFeaturesStep(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final scale = context.vlScale;
    final tl = ctrl.messages.timelineHome;
    final ls = ctrl.messages.librarySafety;
    final oi = ctrl.messages.onboardingInventory;

    return Column(
      key: const ValueKey('onboarding-step-features'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          oi.featuresSubtitle,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        _SectionLabel(tl.mobileHomeStyleLabel),
        VlSegmentedControl<MobileHomeStyle>(
          key: const ValueKey('onboarding-home-style-seg'),
          value: ctrl.prefs.mobileHomeStyle,
          variant: VlSegmentVariant.morphGrid,
          columns: 2,
          options: [
            VlSegmentOption(
              value: MobileHomeStyle.timeline,
              label: tl.mobileHomeStyleTimeline,
            ),
            VlSegmentOption(
              value: MobileHomeStyle.dashboard,
              label: tl.mobileHomeStyleDashboard,
            ),
          ],
          onChanged: ctrl.prefs.setMobileHomeStyle,
        ),
        const SizedBox(height: 14),
        _SharpFeatureToggleCard(
          switchKey: const ValueKey('onboarding-feat-state-notes'),
          icon: 'compass',
          accentColor: t.secondary.base,
          title: tl.toggleStateNotesTitle,
          description: tl.toggleStateNotesDesc,
          value: ctrl.prefs.timelineShowStateNotes,
          onChanged: ctrl.prefs.setTimelineShowStateNotes,
        ),
        const SizedBox(height: 8),
        _SharpFeatureToggleCard(
          switchKey: const ValueKey('onboarding-feat-tolerance-card'),
          icon: 'sparkles',
          accentColor: t.warning.base,
          title: tl.toggleToleranceCardTitle,
          description: tl.toggleToleranceCardDesc,
          value: ctrl.prefs.timelineShowToleranceCard,
          onChanged: ctrl.prefs.setTimelineShowToleranceCard,
        ),
        const SizedBox(height: 8),
        _SharpFeatureToggleCard(
          switchKey: const ValueKey('onboarding-feat-effect-curve'),
          icon: 'curve',
          accentColor: t.primary.base,
          title: ls.showEffectCurveTitle,
          description: ls.showEffectCurveDesc,
          value: ctrl.prefs.showEffectCurve,
          onChanged: ctrl.prefs.setShowEffectCurve,
        ),
        const SizedBox(height: 8),
        _SharpFeatureToggleCard(
          switchKey: const ValueKey('onboarding-feat-tol-attenuation'),
          icon: 'sliders',
          accentColor: t.info.base,
          title: ls.toleranceAttenuationTitle,
          description: ls.toleranceAttenuationDesc,
          value: ctrl.prefs.toleranceAttenuationEnabled,
          onChanged: ctrl.prefs.setToleranceAttenuationEnabled,
        ),
        const SizedBox(height: 8),
        _SharpFeatureToggleCard(
          switchKey: const ValueKey('onboarding-feat-auto-deduct'),
          icon: 'archive',
          accentColor: t.success.base,
          title: oi.autoDeductTitle,
          description: oi.autoDeductDesc,
          value: ctrl.prefs.inventoryAutoDeduct,
          onChanged: ctrl.prefs.setInventoryAutoDeduct,
        ),
      ],
    );
  }

  Widget _buildLibrariesStep(BuildContext context, ValenceAppController ctrl) {
    final t = context.vl;
    final scale = context.vlScale;
    final oi = ctrl.messages.onboardingInventory;
    final loc = ctrl.locale.locale;
    final groups = <JournalGroup>[
      JournalGroup.common,
      JournalGroup.prescription,
      JournalGroup.chinaClass2,
      JournalGroup.chinaClass1,
    ];

    return Column(
      key: const ValueKey('onboarding-step-libraries'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          oi.librariesSubtitle,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: scale.fontSm,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: t.warning.soft,
            border: Border(
              left: BorderSide(color: t.warning.base, width: 3),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: VlIcon('warning', size: 15, color: t.warning.text),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  oi.librariesGateNotice,
                  style: TextStyle(
                    color: t.warning.text,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Core medical & HRT baseline card
        Container(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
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
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      oi.coreLibraryTitle,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontBase,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    color: t.primary.soft,
                    child: Text(
                      oi.coreLibraryAlwaysOnBadge,
                      style: TextStyle(
                        color: t.primary.text,
                        fontSize: scale.fontXs,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                oi.coreLibrarySubtitle,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontXs,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: VlButton(
                  key: const ValueKey('onboarding-core-disclaimer-btn'),
                  size: VlButtonSize.sm,
                  variant: VlButtonVariant.ghost,
                  icon: 'alert-circle',
                  onPressed: () =>
                      unawaited(_showCoreLibraryDisclaimer(context, ctrl)),
                  child: Text(oi.viewDisclaimerBtn),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _LibraryToggleCard(
            group: groups[i],
            copy: journalCategoryCopyFor(loc, groups[i]),
            enabled: ctrl.prefs.isJournalGroupEnabled(groups[i]),
            enabledLabel: oi.libraryEnabledBadge,
            disabledLabel: oi.libraryDisabledBadge,
            viewDisclaimerLabel: oi.viewDisclaimerBtn,
            onToggle: (next) =>
                unawaited(_toggleJournalGroup(context, ctrl, groups[i], next)),
            onViewDisclaimer: () => unawaited(
              confirmJournalGroupDisclaimer(context, ctrl, groups[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: t.textSecondary,
          fontSize: scale.fontXs,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _FocusOptionCard extends StatelessWidget {
  const _FocusOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String description;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
        decoration: BoxDecoration(
          color: selected ? accentColor.withValues(alpha: 0.08) : t.bgSurface,
          border: Border(
            left: BorderSide(
              color: selected ? accentColor : t.dividerStrong,
              width: 3,
            ),
            top: BorderSide(
              color: selected ? accentColor.withValues(alpha: 0.5) : t.dividerHairline,
            ),
            right: BorderSide(
              color: selected ? accentColor.withValues(alpha: 0.5) : t.dividerHairline,
            ),
            bottom: BorderSide(
              color: selected ? accentColor.withValues(alpha: 0.5) : t.dividerHairline,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              color: (selected ? accentColor : t.textMuted).withValues(
                alpha: 0.14,
              ),
              child: Center(
                child: VlIcon(
                  icon,
                  size: 16,
                  color: selected ? accentColor : t.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontBase,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 20,
              height: 20,
              color: selected ? accentColor : t.bgChip,
              child: selected
                  ? Center(
                      child: VlIcon('check', size: 12, color: t.bgBase),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _SharpFeatureToggleCard extends StatelessWidget {
  const _SharpFeatureToggleCard({
    required this.switchKey,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final String icon;
  final Color accentColor;
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
        decoration: BoxDecoration(
          color: t.bgSurface,
          border: Border(
            left: BorderSide(
              color: value ? accentColor : t.dividerStrong,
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
              width: 30,
              height: 30,
              color: (value ? accentColor : t.textMuted).withValues(
                alpha: 0.12,
              ),
              child: Center(
                child: VlIcon(
                  icon,
                  size: 15,
                  color: value ? accentColor : t.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontBase,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            VlSwitch(key: switchKey, value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _LibraryToggleCard extends StatelessWidget {
  const _LibraryToggleCard({
    required this.group,
    required this.copy,
    required this.enabled,
    required this.enabledLabel,
    required this.disabledLabel,
    required this.viewDisclaimerLabel,
    required this.onToggle,
    required this.onViewDisclaimer,
  });

  final JournalGroup group;
  final JournalCategoryCopy copy;
  final bool enabled;
  final String enabledLabel;
  final String disabledLabel;
  final String viewDisclaimerLabel;
  final ValueChanged<bool> onToggle;
  final VoidCallback onViewDisclaimer;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final highRisk =
        group == JournalGroup.chinaClass1 || group == JournalGroup.blackZone;
    final accent = highRisk ? t.danger.base : t.primary.base;

    return Container(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 8),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          left: BorderSide(
            color: enabled ? accent : t.dividerStrong,
            width: 3,
          ),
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
                child: Text(
                  copy.label,
                  style: TextStyle(
                    color: highRisk ? t.danger.text : t.textPrimary,
                    fontSize: scale.fontBase,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                color: enabled
                    ? (highRisk ? t.danger.soft : t.primary.soft)
                    : t.bgChip,
                child: Text(
                  enabled ? enabledLabel : disabledLabel,
                  style: TextStyle(
                    color: enabled
                        ? (highRisk ? t.danger.text : t.primary.text)
                        : t.textMuted,
                    fontSize: scale.fontXs,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              VlSwitch(
                key: ValueKey('onboarding-lib-switch-${group.id}'),
                value: enabled,
                tone: highRisk ? VlTone.danger : VlTone.primary,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            copy.subtitle,
            style: TextStyle(
              color: t.textMuted,
              fontSize: scale.fontXs,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: VlButton(
              size: VlButtonSize.sm,
              variant: VlButtonVariant.ghost,
              icon: 'alert-circle',
              onPressed: onViewDisclaimer,
              child: Text(viewDisclaimerLabel),
            ),
          ),
        ],
      ),
    );
  }
}
