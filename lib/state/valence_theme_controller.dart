import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

/// Applies Valence's strict surface-mode rules to [VlThemeTokens].
///
/// In [VlSurfaceMode.monet], palette-tinted Monet surfaces from `valance_ui`
/// are returned unchanged.
///
/// In non-Monet modes ([VlSurfaceMode.simple] and [VlSurfaceMode.oled]), EVERY
/// background, card, dock, chrome, divider, scrollbar, and neutral text token
/// is resolved to a strictly achromatic grayscale color (`R == G == B`, 0%
/// saturation) while keeping semantic accent ramps (`primary`, `secondary`,
/// `danger`, `success`, `warning`, `info`, `chartSeries`) untouched.
VlThemeTokens applyValenceSurfaceMode(
  VlThemeTokens base,
  VlSurfaceMode mode,
) {
  if (mode == VlSurfaceMode.monet) return base;

  if (!base.isDark) {
    // Simple Light & OLED Light: pure achromatic light ramp (0% saturation).
    return VlThemeTokens(
      resolvedTheme: base.resolvedTheme,
      bgBase: const Color(0xFFFFFFFF),
      bgEditor: const Color(0xFFFFFFFF),
      bgSurface: const Color(0xFFF4F4F4),
      bgActivity: const Color(0xFFEEEEEE),
      bgTitlebar: const Color(0xFFF7F7F7),
      bgSidebar: const Color(0xFFFAFAFA),
      bgElevated: const Color(0xFFFFFFFF),
      bgChip: const Color(0xFFE8E8E8),
      bgHover: const Color(0xFFE0E0E0),
      bgStatusbar: const Color(0xFFF2F2F2),
      dividerHairline: const Color(0xFFE5E5E5),
      dividerStrong: const Color(0xFFCCCCCC),
      textPrimary: const Color(0xFF1C1C1C),
      textSecondary: const Color(0xFF595959),
      textMuted: const Color(0xFF858585),
      textProse: const Color(0xFF242424),
      textStatusbar: const Color(0xFF3D3D3D),
      primary: base.primary,
      secondary: base.secondary,
      danger: base.danger,
      success: base.success,
      warning: base.warning,
      info: base.info,
      chartSeries: base.chartSeries,
      scrollbarThumb: const Color(0xFFC4C4C4),
      sashHandle: const Color(0xFFB8B8B8),
    );
  }

  if (mode == VlSurfaceMode.oled) {
    // OLED Dark: true #000000 backdrop with pure neutral dark-gray cards & dock.
    return VlThemeTokens(
      resolvedTheme: base.resolvedTheme,
      bgBase: const Color(0xFF000000),
      bgEditor: const Color(0xFF000000),
      bgSurface: const Color(0xFF121212),
      bgActivity: const Color(0xFF0E0E0E),
      bgTitlebar: const Color(0xFF000000),
      bgSidebar: const Color(0xFF000000),
      bgElevated: const Color(0xFF1A1A1A),
      bgChip: const Color(0xFF222222),
      bgHover: const Color(0xFF2B2B2B),
      bgStatusbar: const Color(0xFF000000),
      dividerHairline: const Color(0xFF222222),
      dividerStrong: const Color(0xFF363636),
      textPrimary: const Color(0xFFF2F2F2),
      textSecondary: const Color(0xFFB3B3B3),
      textMuted: const Color(0xFF7D7D7D),
      textProse: const Color(0xFFEAEAEA),
      textStatusbar: const Color(0xFFB8B8B8),
      primary: base.primary,
      secondary: base.secondary,
      danger: base.danger,
      success: base.success,
      warning: base.warning,
      info: base.info,
      chartSeries: base.chartSeries,
      scrollbarThumb: const Color(0xFF454545),
      sashHandle: const Color(0xFF595959),
    );
  }

  // Simple Dark: neutral charcoal ramp (0% saturation across every surface).
  return VlThemeTokens(
    resolvedTheme: base.resolvedTheme,
    bgBase: const Color(0xFF141414),
    bgEditor: const Color(0xFF141414),
    bgSurface: const Color(0xFF1E1E1E),
    bgActivity: const Color(0xFF1A1A1A),
    bgTitlebar: const Color(0xFF101010),
    bgSidebar: const Color(0xFF121212),
    bgElevated: const Color(0xFF262626),
    bgChip: const Color(0xFF2C2C2C),
    bgHover: const Color(0xFF343434),
    bgStatusbar: const Color(0xFF101010),
    dividerHairline: const Color(0xFF2A2A2A),
    dividerStrong: const Color(0xFF3D3D3D),
    textPrimary: const Color(0xFFF0F0F0),
    textSecondary: const Color(0xFFB5B5B5),
    textMuted: const Color(0xFF828282),
    textProse: const Color(0xFFE8E8E8),
    textStatusbar: const Color(0xFFBDBDBD),
    primary: base.primary,
    secondary: base.secondary,
    danger: base.danger,
    success: base.success,
    warning: base.warning,
    info: base.info,
    chartSeries: base.chartSeries,
    scrollbarThumb: const Color(0xFF4D4D4D),
    sashHandle: const Color(0xFF616161),
  );
}

/// App-level [VlThemeController] subclass that guarantees zero-saturation
/// surfaces across cards, navigation docks, and chrome whenever [surfaceMode]
/// is not [VlSurfaceMode.monet].
class ValenceThemeController extends VlThemeController {
  ValenceThemeController({
    super.defaultTheme,
    super.defaultAccent,
    super.defaultPalette,
    super.defaultMonetSeed,
    super.defaultMonetHarmony,
    super.defaultMonetFollowSystem,
    super.defaultSurfaceMode,
  });

  VlThemeTokens? _cachedAppTokens;
  ThemeData? _cachedAppMaterialTheme;

  @override
  void notifyListeners() {
    _cachedAppTokens = null;
    _cachedAppMaterialTheme = null;
    super.notifyListeners();
  }

  @override
  VlThemeTokens get tokens => _cachedAppTokens ??= applyValenceSurfaceMode(
    super.tokens,
    surfaceMode,
  );

  @override
  ThemeData get materialTheme =>
      _cachedAppMaterialTheme ??= buildValanceMaterialTheme(tokens);
}
