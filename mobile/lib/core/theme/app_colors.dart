import 'dart:ui';
import 'package:flutter/material.dart';

class AppColors {
  // LocalFix Signature Trade Blue, Tool Orange & Charcoal Brand Palette (matching the LocalFix Logo)
  static const Color primary = Color(0xFF1580D8); // Logo Royal Trade Blue
  static const Color primaryAccent = Color(0xFF2196F3); // Bright Electric Blue
  static const Color primaryVivid = Color(0xFF38BDF8); // Sky Blue Highlight
  static const Color primaryDeep = Color(0xFF0C4A8A); // Deep Industrial Navy
  static const Color primaryLight = Color(0xFFE0F2FE); // Soft Ice Blue Tint
  static const Color primarySurface = Color(0xFFF0F9FF); // Clean Blue Surface
  static const Color primaryDark = Color(0xFF12161F); // Deep Logo Charcoal

  // Unified Brand Accents (Trade Blue + Tool Orange from the Logo)
  static const Color fbBlue = Color(0xFF1580D8);
  static const Color fbLikeBlue = Color(0xFF2196F3);
  static const Color fbLoveRed = Color(0xFFFA383E);
  static const Color fbGreen = Color(0xFF10B981);
  static const Color fbYellow = Color(0xFFF59E0B);
  static const Color brandOrange = Color(0xFFF58220); // Logo Gear & Services Orange
  static const Color fbOrange = brandOrange;

  // Light Mode Palette (Clean Crisp Cool-Slate White)
  static const Color fbLightBg = Color(0xFFF3F6FA);
  static const Color fbWhite = Color(0xFFFFFFFF);
  static const Color fbLightInput = Color(0xFFE9EFF6);
  static const Color fbLightBorder = Color(0xFFD6E0EC);
  static const Color fbLightDivider = Color(0xFFE2E8F0);
  static const Color fbLightTextPrimary = Color(0xFF0F172A);
  static const Color fbLightTextSecondary = Color(0xFF475569);
  static const Color fbLightIcon = Color(0xFF1E293B);

  // Dark Mode Palette (Sleek Industrial Charcoal matching Logo Background #3C3C3C)
  static const Color fbDarkBg = Color(0xFF12161F);
  static const Color fbCardBg = Color(0xFF1B212E);
  static const Color fbSurface = Color(0xFF222938);
  static const Color fbInputBg = Color(0xFF273043);
  static const Color fbDivider = Color(0xFF313B50);
  static const Color fbHover = Color(0xFF2D374B);

  // Dark Mode Text Colors
  static const Color fbTextPrimary = Color(0xFFF8FAFC);
  static const Color fbTextSecondary = Color(0xFFCBD5E1);
  static const Color fbTextMuted = Color(0xFF94A3B8);

  // Secondary Accents
  static const Color indigo = Color(0xFF0284C7);
  static const Color emerald = Color(0xFF10B981);
  static const Color amber = Color(0xFFF58220);
  static const Color rose = Color(0xFFEF4444);

  // Common UI Aliases
  static const Color deepBg = Color(0xFF12161F);
  static const Color background = Color(0xFF12161F);
  static const Color surface = Color(0xFF1B212E);
  static const Color cardBackground = Color(0xFF1B212E);
  static const Color border = Color(0xFF313B50);
  static const Color accentSuccess = Color(0xFF10B981);
  static const Color accentWarning = Color(0xFFF58220);
  static const Color accentDanger = Color(0xFFFA383E);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textSubtle = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color textLight = Color(0xFFF8FAFC);
  static const Color bgOffWhite = Color(0xFFF3F6FA);
  static const Color cardBorder = Color(0xFF313B50);
  static const Color purpleBorder = Color(0xFF2196F3);

  // Gradients (Trade Blue -> Sky Blue & Trade Blue -> Tool Orange)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF1580D8), Color(0xFF2196F3)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient messengerGradient = LinearGradient(
    colors: [Color(0xFF1580D8), Color(0xFF0284C7), Color(0xFF38BDF8)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient storyRingGradient = LinearGradient(
    colors: [Color(0xFF1580D8), Color(0xFF38BDF8), Color(0xFFF58220)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleHeaderGradient = LinearGradient(
    colors: [Color(0xFF1580D8), Color(0xFF0C4A8A)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient cardGlowGradient = LinearGradient(
    colors: [Color(0xFF2196F3), Color(0xFF1580D8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Dynamic Theme Helpers
  static Color scaffoldBg(bool isDark) => isDark ? fbDarkBg : fbLightBg;
  static Color cardBg(bool isDark) => isDark ? fbCardBg : fbWhite;
  static Color inputBg(bool isDark) => isDark ? fbInputBg : fbLightInput;
  static Color borderCol(bool isDark) => isDark ? fbDivider : fbLightBorder;
  static Color dividerCol(bool isDark) => isDark ? fbDivider : fbLightDivider;
  static Color textPrimaryCol(bool isDark) => isDark ? fbTextPrimary : fbLightTextPrimary;
  static Color textSecondaryCol(bool isDark) => isDark ? fbTextSecondary : fbLightTextSecondary;
  static Color iconCol(bool isDark) => isDark ? fbTextPrimary : fbLightIcon;

  /// Claymorphism + Soft Glass Card Decoration
  static BoxDecoration clayCard({
    required bool isDark,
    double radius = 24,
    Color? color,
  }) {
    final base = color ?? (isDark ? const Color(0xFF1B212E) : Colors.white);
    return BoxDecoration(
      color: base,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.90),
        width: 1.4,
      ),
      boxShadow: [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.45)
              : const Color(0xFF1580D8).withValues(alpha: 0.10),
          blurRadius: 20,
          offset: const Offset(0, 10),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: isDark
              ? const Color(0xFF2196F3).withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.95),
          blurRadius: 10,
          offset: const Offset(-4, -4),
        ),
      ],
    );
  }

  /// Frosted Glassmorphism + Claymorphic Highlight Container
  static Widget glassClayContainer({
    required Widget child,
    required bool isDark,
    double radius = 26,
    double blur = 16,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
    Color? tint,
  }) {
    final bgColor = tint ??
        (isDark
            ? const Color(0xFF1B212E).withValues(alpha: 0.78)
            : Colors.white.withValues(alpha: 0.82));
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.white.withValues(alpha: 0.85),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1580D8).withValues(alpha: isDark ? 0.22 : 0.12),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  /// Inflated Claymorphic Pill Button Decoration
  static BoxDecoration clayButton({
    Color color = primary,
    double radius = 28,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: [
          Color.lerp(color, Colors.white, 0.14)!,
          color,
          Color.lerp(color, Colors.black, 0.12)!,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.2),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: 0.36),
          blurRadius: 16,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }
}
