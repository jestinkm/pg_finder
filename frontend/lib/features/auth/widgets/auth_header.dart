import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_animations.dart';

/// Consistent header used across authentication screens.
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.badgeText,
  });

  final String title;
  final String subtitle;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isCompact = MediaQuery.sizeOf(context).width < 360;

    return FadeSlideEntrance(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (badgeText != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.softTeal,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badgeText!,
                style: const TextStyle(
                  color: AppTheme.teal,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            title,
            style: textTheme.headlineMedium?.copyWith(
              fontSize: isCompact ? 24 : 28,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: textTheme.bodyLarge?.copyWith(
              fontSize: isCompact ? 14.5 : 15.5,
            ),
          ),
        ],
      ),
    );
  }
}

