import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Displays the PG Finder application logo cleanly with rounded framing and
/// a crisp fallback icon if asset decoding fails in isolated environments.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 88,
    this.borderRadius = 24,
    this.padding = 12,
  });

  static const String assetPath = 'assets/images/app_logo.png';

  final double size;
  final double borderRadius;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.deepBlue.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          Icons.home_work_rounded,
          size: size * 0.52,
          color: AppTheme.deepBlue,
        ),
      ),
    );
  }
}
