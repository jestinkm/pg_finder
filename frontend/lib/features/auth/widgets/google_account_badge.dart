import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Displays a verified Google account card inside registration forms with
/// options to switch accounts or revert to email/password registration.
class GoogleAccountBadge extends StatelessWidget {
  const GoogleAccountBadge({
    super.key,
    required this.email,
    this.name,
    this.photoUrl,
    required this.onSwitchAccount,
    required this.onDisconnect,
    this.isDisabled = false,
  });

  final String email;
  final String? name;
  final String? photoUrl;
  final VoidCallback onSwitchAccount;
  final VoidCallback onDisconnect;
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softTeal.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.teal.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
                child: photoUrl != null && photoUrl!.isNotEmpty
                    ? ClipOval(
                        child: Image.network(
                          photoUrl!,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.verified_user_rounded,
                            color: AppTheme.teal,
                            size: 20,
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.verified_user_rounded,
                        color: AppTheme.teal,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      (name != null && name!.trim().isNotEmpty)
                          ? name!.trim()
                          : 'Google Account Connected',
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        color: AppTheme.deepBlue,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email,
                      style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.check_circle_rounded,
                      color: AppTheme.teal,
                      size: 14,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Verified',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.teal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Name and email are filled automatically. Complete the required details below to finish creating your account.',
            style: textTheme.bodySmall?.copyWith(
              color: AppTheme.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              TextButton.icon(
                onPressed: isDisabled ? null : onSwitchAccount,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                label: const Text('Switch Google Account'),
              ),
              TextButton(
                onPressed: isDisabled ? null : onDisconnect,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppTheme.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('Use password instead'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Clean horizontal separator used between credential and Google Sign-In blocks.
class AuthDivider extends StatelessWidget {
  const AuthDivider({
    super.key,
    this.label = 'OR',
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Elevated-border Material surface card wrapping authentication forms cleanly.
class AuthFormCard extends StatelessWidget {
  const AuthFormCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.deepBlue.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
