import 'package:flutter/material.dart';

class AppColors {
  // ── Light ──
  static const surface          = Color(0xFFF9F2D0);
  static const surfaceElevated  = Color(0xFFFDFAF0);
  static const primary          = Color(0xFF61428A);
  static const onPrimary        = Color(0xFFF9F2D0);
  static const highlights       = Color(0xFFDFD9E8);
  static const border           = Color(0xFFDFD9E8);
  static const generalText      = Color(0xFF383E40);
  static const textOnDark       = Color(0xFFF9F2D0);
  static const positive         = Color(0xFF5A9E5D);
  static const positiveLight    = Color(0xFFE8F5E9);
  static const negative         = Color(0xFFD45248);
  static const negativeLight    = Color(0xFFFCECEB);
  static const overdueAmber     = Color(0xFFC88A2A);
  static const skeletonBase     = Color(0xFFE0DAF0);
  static const skeletonHighlight = Color(0xFFF9F2D0);

  // Glass tokens (light) — not const because Color.fromRGBO is not a const constructor for withOpacity
  static final glass       = const Color(0xFFFDFAF0).withValues(alpha: 0.85);
  static final glassBorder = const Color(0xFF61428A).withValues(alpha: 0.18);

  // ── Dark ──
  static const darkSurface          = Color(0xFF1E1529);
  static const darkSurfaceElevated  = Color(0xFF2A1F3D);
  static const darkPrimary          = Color(0xFF9B6FD6);
  static const darkAccent           = Color(0xFFF5C842);
  static const darkHighlights       = Color(0xFF3A2C54);
  static const darkBorder           = Color(0xFF4A3868);
  static const darkGeneralText      = Color(0xFFEDE6F8);
  static const darkPositive         = Color(0xFF4ADE80);
  static const darkNegative         = Color(0xFFF87171);
  static const darkOverdueAmber     = Color(0xFFFBB040);
  static const darkSkeletonBase     = Color(0xFF2E2248);
  static const darkSkeletonHighlight = Color(0xFF3D3010);

  // Glass tokens (dark)
  static final darkGlass       = const Color(0xFF1E1529).withValues(alpha: 0.85);
  static final darkGlassBorder = const Color(0xFF9B6FD6).withValues(alpha: 0.20);

  // ── Tag palette (8 colours, hashed by tag name) ──
  static const tagPalette = <Color>[
    Color(0xFF61428A), // Deep purple
    Color(0xFF2E8B7A), // Warm teal
    Color(0xFFC88A2A), // Amber
    Color(0xFFC94F6D), // Rose
    Color(0xFF3B7DD8), // Sky blue
    Color(0xFF5A9E5D), // Sage green
    Color(0xFFC4603A), // Terracotta
    Color(0xFF546E8A), // Slate
  ];

  // ── Avatar pastel palette (12 colours, hashed by person name) ──
  static const avatarPalette = <Color>[
    Color(0xFFB39DDB), // Lavender
    Color(0xFF80CBC4), // Soft teal
    Color(0xFFFFCC80), // Peach
    Color(0xFFF48FB1), // Blush
    Color(0xFF90CAF9), // Sky
    Color(0xFFA5D6A7), // Mint
    Color(0xFFFFAB91), // Coral
    Color(0xFFB0BEC5), // Silver
    Color(0xFFCE93D8), // Lilac
    Color(0xFF80DEEA), // Cyan
    Color(0xFFEF9A9A), // Rose
    Color(0xFFC5E1A5), // Lime
  ];

  // ── Legacy alias (kept for any code still referencing AppColors.dark) ──
  static const dark = darkSurface;
}

/// Convenience extension — use `context.appTextColor` instead of
/// manually checking brightness in every widget.
extension AppTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get appTextColor => isDark ? AppColors.darkGeneralText : AppColors.generalText;
  Color get appHighlights => isDark ? AppColors.darkHighlights : AppColors.highlights;
  // darkBorder spec value (#4A3868) has insufficient contrast on darkSurface —
  // use a brighter value to keep borders legible.
  Color get appBorder => isDark ? const Color(0xFF7A6BA8) : AppColors.border;
  Color get appInputBorder => isDark ? AppColors.darkPrimary.withValues(alpha: 0.6) : AppColors.border;
  Color get appSurface => isDark ? AppColors.darkSurface : AppColors.surface;
  Color get appSurfaceElevated => isDark ? AppColors.darkSurfaceElevated : AppColors.surfaceElevated;
  Color get appPositiveLight => isDark ? AppColors.darkPositive.withValues(alpha: 0.15) : AppColors.positiveLight;
  Color get appNegativeLight => isDark ? AppColors.darkNegative.withValues(alpha: 0.15) : AppColors.negativeLight;
}
