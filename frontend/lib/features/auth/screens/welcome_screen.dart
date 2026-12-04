import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/primary_button.dart';
import '../providers/auth_provider.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AuthProvider authProvider = context.watch<AuthProvider>();

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double horizontalPad =
                Responsive.authHorizontalPadding(constraints.maxWidth);
            final bool isCompact = Responsive.isCompact(constraints.maxWidth);
            final bool isLandscape = Responsive.isLandscape(context);

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: 20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 40).clamp(0.0, 2000.0),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        FadeSlideEntrance(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (authProvider.sessionNotice != null) ...<Widget>[
                                ErrorBanner(
                                  message: authProvider.sessionNotice!,
                                ),
                                const SizedBox(height: 14),
                              ],
                              const SizedBox(height: 8),
                              _IllustrationPlaceholder(
                                compact: isLandscape || isCompact,
                              ),
                              SizedBox(height: isLandscape ? 18 : 26),
                              Text(
                                'Find Your Perfect PG',
                                style: textTheme.headlineMedium?.copyWith(
                                  fontSize: isCompact ? 26 : 30,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Discover comfortable and affordable accommodation near you.',
                                style: textTheme.bodyLarge,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 90),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              PrimaryButton(
                                label: 'Login',
                                onPressed: () {
                                  authProvider.clearErrors();
                                  authProvider.clearSessionNotice();
                                  context.push(AppRoutes.login);
                                },
                              ),
                              const SizedBox(height: 12),
                              AnimatedPressScale(
                                child: OutlinedButton(
                                  onPressed: () {
                                    authProvider.clearErrors();
                                    authProvider.clearSessionNotice();
                                    context.push(AppRoutes.roleSelection);
                                  },
                                  child: const Text('Create Account'),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _IllustrationPlaceholder extends StatelessWidget {
  const _IllustrationPlaceholder({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 168 : 220),
      padding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: compact ? 18 : 26,
      ),
      decoration: BoxDecoration(
        color: AppTheme.deepBlue,
        borderRadius: BorderRadius.circular(26),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.deepBlue.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: compact ? 72 : 88,
              height: compact ? 72 : 88,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.apartment_rounded,
                size: compact ? 40 : 48,
                color: Colors.white,
              ),
            ),
            SizedBox(height: compact ? 14 : 18),
            const Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                _FeatureChip(icon: Icons.bed_rounded, label: 'Verified PGs'),
                _FeatureChip(icon: Icons.wifi_rounded, label: 'Amenities'),
                _FeatureChip(
                  icon: Icons.verified_user_rounded,
                  label: 'Trusted Owners',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

