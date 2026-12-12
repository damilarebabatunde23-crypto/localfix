import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Clean LocalFix brand logo: image only with transparent background and crisp border.
class LocalFixLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool isDark;
  final double fontSize;

  const LocalFixLogo({
    super.key,
    this.size = 32,
    this.showWordmark = false,
    this.isDark = false,
    this.fontSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.24;
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.38)
              : AppColors.primary.withValues(alpha: 0.55),
          width: 1.6,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((radius - 1.5).clamp(0, radius)),
        child: Padding(
          padding: EdgeInsets.all(size * 0.06),
          child: Image.asset(
            'assets/images/logo_pro.png',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Image.asset(
              'assets/images/logo.jpg',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Container(
                color: Colors.transparent,
                alignment: Alignment.center,
                child: Text(
                  'LF',
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF111827),
                    fontWeight: FontWeight.w900,
                    fontSize: size * 0.42,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!showWordmark) return badge;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'localfix',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark ? const Color(0xFF38BDF8) : AppColors.primary,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
        ),
      ],
    );
  }
}
