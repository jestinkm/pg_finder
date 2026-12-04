import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_banner.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';

/// Post-authentication role destination (User Home Screen / Owner Dashboard).
/// Loads profile updates via `GET /api/auth/me` and supports logout.
class RoleHomePlaceholderScreen extends StatelessWidget {
  const RoleHomePlaceholderScreen({
    super.key,
    required this.expectedRole,
  });

  final UserRole expectedRole;

  Future<void> _handleRefreshProfile(BuildContext context) async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.refreshProfile();
    if (!context.mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile synced with server')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final UserModel? user = authProvider.user;

    final bool isOwner = expectedRole == UserRole.owner;

    return Scaffold(
      appBar: AppBar(
        title: Text(isOwner ? 'Owner Dashboard' : 'User Home'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sync Profile',
            onPressed: authProvider.isRefreshingProfile
                ? null
                : () => _handleRefreshProfile(context),
            icon: authProvider.isRefreshingProfile
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              await authProvider.logout();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Logged out successfully')),
                );
                AppRouter.navigateIfNeeded(context, AppRoutes.login);
              }
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (authProvider.errorMessage != null) ...<Widget>[
                    ErrorBanner(message: authProvider.errorMessage!),
                    const SizedBox(height: 16),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: isOwner
                                ? AppTheme.deepBlue.withValues(alpha: 0.12)
                                : AppTheme.softTeal,
                            child: Icon(
                              isOwner
                                  ? Icons.real_estate_agent_rounded
                                  : Icons.person_rounded,
                              size: 34,
                              color: isOwner ? AppTheme.deepBlue : AppTheme.teal,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Welcome, ${user?.name ?? ''}',
                            style: Theme.of(context).textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            user?.email ?? '',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          Chip(
                            label: Text(
                              user?.role.displayName ?? expectedRole.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.deepBlue,
                              ),
                            ),
                            backgroundColor: AppTheme.softTeal,
                            side: BorderSide.none,
                          ),
                          const Divider(height: 32),
                          if (user != null) ...<Widget>[
                            _ProfileRow(
                              icon: Icons.phone_outlined,
                              label: 'Phone',
                              value: user.phone,
                            ),
                            if (user.address != null &&
                                user.address!.isNotEmpty)
                              _ProfileRow(
                                icon: Icons.location_on_outlined,
                                label: 'Address',
                                value: user.address!,
                              ),
                            if (user.occupation != null)
                              _ProfileRow(
                                icon: Icons.work_outline_rounded,
                                label: 'Occupation',
                                value: user.occupation!,
                              ),
                            if (user.educationDetails?.institutionName != null)
                              _ProfileRow(
                                icon: Icons.school_outlined,
                                label: 'Institution',
                                value: user.educationDetails!.institutionName!,
                              ),
                            if (user.employmentDetails?.companyName != null)
                              _ProfileRow(
                                icon: Icons.business_outlined,
                                label: 'Company',
                                value: user.employmentDetails!.companyName!,
                              ),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            isOwner
                                ? 'PG management features will be added in the next phase.'
                                : 'PG discovery & booking features will be added in the next phase.',
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
