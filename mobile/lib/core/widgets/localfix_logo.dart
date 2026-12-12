import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Clean borderless LocalFix brand logo — renders the full transparent emblem clearly.
class LocalFixLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool isDark;
  final double fontSize;

  const LocalFixLogo({
    super.key,
    this.size = 40,
    this.showWordmark = false,
    this.isDark = false,
    this.fontSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final logoImage = SizedBox(
      height: size,
      child: Image.asset(
        'assets/images/logo_pro.png',
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/images/logo.jpg',
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Text(
            'LocalFix',
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.primary,
              fontWeight: FontWeight.w900,
              fontSize: size * 0.55,
            ),
          ),
        ),
      ),
    );

    if (!showWordmark) return logoImage;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        logoImage,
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
