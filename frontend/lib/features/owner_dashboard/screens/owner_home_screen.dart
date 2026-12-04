import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../pg_listings/models/pg_model.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../providers/owner_pg_provider.dart';
import '../widgets/owner_pg_card.dart';

class OwnerHomeScreen extends StatelessWidget {
  const OwnerHomeScreen({
    super.key,
    required this.onNavigateToMyPgs,
    required this.onNavigateToFavourites,
    required this.onNavigateToProfile,
  });

  final VoidCallback onNavigateToMyPgs;
  final VoidCallback onNavigateToFavourites;
  final VoidCallback onNavigateToProfile;

  Future<void> _confirmDelete(
    BuildContext context,
    OwnerPgProvider ownerProvider,
    PgModel pg,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete PG Listing'),
          content: Text(
            'Are you sure you want to delete "${pg.pgName}"? This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
                minimumSize: const Size(88, 40),
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final bool deleted = await ownerProvider.deletePg(pg.id);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? 'PG listing deleted successfully'
              : (ownerProvider.errorMessage ?? 'Failed to delete listing'),
        ),
      ),
    );
  }

  Future<void> _toggleStatus(
    BuildContext context,
    OwnerPgProvider ownerProvider,
    PgModel pg,
  ) async {
    final bool ok = await ownerProvider.togglePgActive(pg);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (pg.isActive
                  ? '"${pg.pgName}" deactivated'
                  : '"${pg.pgName}" activated')
              : (ownerProvider.errorMessage ?? 'Unable to update status'),
        ),
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    final OwnerPgProvider ownerProvider = context.read<OwnerPgProvider>();
    final NotificationProvider notificationProvider =
        context.read<NotificationProvider>();

    await notificationProvider.removeDeviceOnLogout();
    await authProvider.logout();
    ownerProvider.reset();
    notificationProvider.reset();

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logged out successfully')),
      );
      context.go(AppRoutes.welcome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final OwnerPgProvider ownerProvider = context.watch<OwnerPgProvider>();
    final String ownerName = authProvider.user?.name ?? 'Owner';
    final List<PgModel> recentListings = ownerProvider.recentListings;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner Dashboard'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push(AppRoutes.notifications),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push(AppRoutes.ownerProfile),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () => _handleLogout(context),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'owner_home_add_fab',
        onPressed: () => context.push(AppRoutes.ownerAddPg),
        backgroundColor: AppTheme.teal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_home_work_rounded),
        label: const Text('Add New PG'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ownerProvider.loadMyListings(),
          child: CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _OwnerWelcomeBanner(
                        ownerName: ownerName,
                        onAddPg: () => context.push(AppRoutes.ownerAddPg),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _StatCard(
                              title: 'Total PG Listings',
                              value: '${ownerProvider.totalListings}',
                              icon: Icons.apartment_rounded,
                              accentColor: AppTheme.deepBlue,
                              onTap: onNavigateToMyPgs,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              title: 'Total Favourites',
                              value: '${ownerProvider.totalFavourites}',
                              icon: Icons.favorite_rounded,
                              accentColor: AppTheme.teal,
                              onTap: onNavigateToFavourites,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _CompactStatusCard(
                              label: '${ownerProvider.activeListings} Active',
                              subtitle: 'Visible to seekers',
                              icon: Icons.check_circle_outline_rounded,
                              color: AppTheme.teal,
                              onTap: onNavigateToMyPgs,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _CompactStatusCard(
                              label:
                                  '${ownerProvider.inactiveListings} Inactive',
                              subtitle: 'Hidden from search',
                              icon: Icons.pause_circle_outline_rounded,
                              color: const Color(0xFF64748B),
                              onTap: onNavigateToMyPgs,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          ActionChip(
                            avatar: const Icon(
                              Icons.view_list_rounded,
                              size: 16,
                              color: AppTheme.deepBlue,
                            ),
                            label: const Text('Manage My PGs'),
                            backgroundColor: AppTheme.softTeal,
                            side: BorderSide.none,
                            onPressed: onNavigateToMyPgs,
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.favorite_outline_rounded,
                              size: 16,
                              color: AppTheme.deepBlue,
                            ),
                            label: const Text('Favourites Stats'),
                            backgroundColor: AppTheme.softTeal,
                            side: BorderSide.none,
                            onPressed: onNavigateToFavourites,
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                              color: AppTheme.deepBlue,
                            ),
                            label: const Text('Owner Profile'),
                            backgroundColor: AppTheme.softTeal,
                            side: BorderSide.none,
                            onPressed: onNavigateToProfile,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'Recently Added PG Listings',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (ownerProvider.listings.isNotEmpty)
                            TextButton(
                              onPressed: onNavigateToMyPgs,
                              child: const Text('View All'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (ownerProvider.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: PgLoadingView(message: 'Loading your PG listings...'),
                )
              else if (ownerProvider.errorMessage != null &&
                  ownerProvider.listings.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: PgErrorView(
                    message: ownerProvider.errorMessage!,
                    onRetry: () => ownerProvider.loadMyListings(),
                  ),
                )
              else if (recentListings.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: PgEmptyView(
                    icon: Icons.add_business_outlined,
                    title: 'No PG listings yet',
                    subtitle:
                        'Add your first PG property to start receiving inquiries from students and employees.',
                    actionLabel: 'Add New PG',
                    onAction: () => context.push(AppRoutes.ownerAddPg),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                  sliver: SliverList.separated(
                    itemCount: recentListings.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (BuildContext context, int index) {
                      final PgModel pg = recentListings[index];
                      return OwnerPgCard(
                        pg: pg,
                        isDeleting: ownerProvider.deletingPgId == pg.id,
                        isTogglingStatus:
                            ownerProvider.togglingStatusPgId == pg.id,
                        onViewDetails: () =>
                            context.push(AppRoutes.pgDetailsPath(pg.id)),
                        onToggleActive: () =>
                            _toggleStatus(context, ownerProvider, pg),
                        onEdit: () => context.push(
                          AppRoutes.ownerEditPg,
                          extra: pg,
                        ),
                        onDelete: () =>
                            _confirmDelete(context, ownerProvider, pg),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerWelcomeBanner extends StatelessWidget {
  const _OwnerWelcomeBanner({
    required this.ownerName,
    required this.onAddPg,
  });

  final String ownerName;
  final VoidCallback onAddPg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppTheme.deepBlue,
            AppTheme.navyAccent,
            AppTheme.teal,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Welcome, $ownerName',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Manage your PG accommodations, pricing, and availability.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.86),
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAddPg,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.deepBlue,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Add New PG'),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accentColor, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 26,
                      color: AppTheme.deepBlue,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactStatusCard extends StatelessWidget {
  const _CompactStatusCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 14.5,
                            color: AppTheme.deepBlue,
                          ),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
