import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../bookings/widgets/booking_widgets.dart';
import '../../chat/providers/chat_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../notifications/services/notification_service.dart';
import '../../notifications/widgets/daily_quote_card.dart';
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
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);

    await notificationProvider.removeDeviceOnLogout();
    ownerProvider.reset();
    notificationProvider.reset();
    try {
      if (context.mounted) {
        context.read<BookingProvider>().reset();
        context.read<ChatProvider>().reset();
      }
    } catch (_) {}
    await authProvider.logout();

    if (messenger != null && messenger.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Logged out successfully')),
      );
    }
    if (context.mounted) {
      AppRouter.navigateIfNeeded(context, AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final OwnerPgProvider ownerProvider = context.watch<OwnerPgProvider>();
    NotificationProvider? notificationProvider;
    try {
      notificationProvider = context.watch<NotificationProvider>();
    } catch (_) {}
    BookingProvider? bookingProvider;
    ChatProvider? chatProvider;
    try {
      bookingProvider = context.watch<BookingProvider>();
    } catch (_) {}
    try {
      chatProvider = context.watch<ChatProvider>();
    } catch (_) {}
    final String ownerName = authProvider.user?.name ?? 'Owner';
    final List<PgModel> recentListings = ownerProvider.recentListings;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner Dashboard'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Messages',
            onPressed: () => context.push(AppRoutes.conversations),
            icon: AnimatedNotificationBadge(
              count: chatProvider?.totalUnreadCount ?? 0,
              child: const Icon(Icons.chat_bubble_outline_rounded),
            ),
          ),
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
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            final double horizontalPad = Responsive.horizontalPadding(width);
            final double sectionGap = Responsive.sectionSpacing(width);
            final bool isCompact = Responsive.isCompact(width);
            final bool twoColumn = Responsive.isTwoColumn(width);

            final DailyQuoteInfo ownerQuote =
                notificationProvider?.effectiveDailyQuote ??
                    NotificationProvider.fallbackDailyQuote;

            return RefreshIndicator(
              onRefresh: () async {
                await Future.wait<void>(<Future<void>>[
                  ownerProvider.loadMyListings(),
                  if (notificationProvider != null)
                    notificationProvider.loadNotifications(),
                  if (bookingProvider != null)
                    bookingProvider.loadOwnerBookings(),
                  if (chatProvider != null) chatProvider.loadConversations(),
                ]);
              },
              child: CustomScrollView(
                slivers: <Widget>[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        8,
                        horizontalPad,
                        8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          FadeSlideEntrance(
                            child: _OwnerWelcomeBanner(
                              ownerName: ownerName,
                              isCompact: isCompact,
                              isWide: twoColumn,
                              onAddPg: () => context.push(AppRoutes.ownerAddPg),
                            ),
                          ),
                          SizedBox(height: isCompact ? 12 : 14),
                          FadeSlideEntrance(
                            delay: const Duration(milliseconds: 60),
                            child: _OwnerStatsGrid(
                              isCompact: width < 310,
                              isWide: twoColumn,
                              totalListings: ownerProvider.totalListings,
                              totalFavourites: ownerProvider.totalFavourites,
                              activeListings: ownerProvider.activeListings,
                              inactiveListings: ownerProvider.inactiveListings,
                              onNavigateToMyPgs: onNavigateToMyPgs,
                              onNavigateToFavourites: onNavigateToFavourites,
                            ),
                          ),
                          const SizedBox(height: 10),
                          FadeSlideEntrance(
                            delay: const Duration(milliseconds: 100),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: <Widget>[
                                ActionChip(
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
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
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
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
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.inbox_outlined,
                                    size: 16,
                                    color: AppTheme.deepBlue,
                                  ),
                                  label: Text(
                                    bookingProvider != null &&
                                            bookingProvider.ownerCounts.pending >
                                                0
                                        ? 'Booking Requests (${bookingProvider.ownerCounts.pending})'
                                        : 'Booking Requests',
                                  ),
                                  backgroundColor: AppTheme.softTeal,
                                  side: BorderSide.none,
                                  onPressed: () =>
                                      context.push(AppRoutes.ownerBookings),
                                ),
                                ActionChip(
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 16,
                                    color: AppTheme.deepBlue,
                                  ),
                                  label: Text(
                                    (chatProvider?.totalUnreadCount ?? 0) > 0
                                        ? 'Messages (${chatProvider!.totalUnreadCount})'
                                        : 'Messages',
                                  ),
                                  backgroundColor: AppTheme.softTeal,
                                  side: BorderSide.none,
                                  onPressed: () =>
                                      context.push(AppRoutes.conversations),
                                ),
                                ActionChip(
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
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
                          ),
                          SizedBox(height: isCompact ? 10 : 12),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  'Recently Added PG Listings',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              if (ownerProvider.listings.isNotEmpty)
                                TextButton(
                                  style: TextButton.styleFrom(
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    minimumSize: const Size(0, 34),
                                  ),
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
                      child: PgLoadingView(
                        message: 'Loading your PG listings...',
                      ),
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
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        0,
                        horizontalPad,
                        16,
                      ),
                      sliver: SliverList.separated(
                        itemCount: twoColumn
                            ? (recentListings.length / 2).ceil()
                            : recentListings.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (BuildContext context, int index) {
                          if (!twoColumn) {
                            final PgModel pg = recentListings[index];
                            return FadeSlideEntrance(
                              delay: Duration(
                                milliseconds: 40 * index.clamp(0, 5),
                              ),
                              child: _buildOwnerCard(
                                context,
                                ownerProvider,
                                pg,
                              ),
                            );
                          }

                          final int first = index * 2;
                          final int second = first + 1;
                          return FadeSlideEntrance(
                            delay: Duration(
                              milliseconds: 40 * index.clamp(0, 5),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: _buildOwnerCard(
                                    context,
                                    ownerProvider,
                                    recentListings[first],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: second < recentListings.length
                                      ? _buildOwnerCard(
                                          context,
                                          ownerProvider,
                                          recentListings[second],
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  if (bookingProvider != null || chatProvider != null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        8,
                        horizontalPad,
                        96,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            DailyQuoteCard(
                              quoteText: ownerQuote.text,
                              author: ownerQuote.author,
                              category: ownerQuote.category,
                              dateLabel: ownerQuote.date,
                              isFallback: notificationProvider
                                      ?.isUsingOfflineFallbackQuote ??
                                  true,
                              isCompact: isCompact,
                            ),
                            SizedBox(height: sectionGap),
                            if (bookingProvider != null)
                              _OwnerBookingRequestsSection(
                                bookingProvider: bookingProvider,
                              ),
                            if (bookingProvider != null && chatProvider != null)
                              SizedBox(height: sectionGap),
                            if (chatProvider != null)
                              _OwnerMessagesSection(
                                chatProvider: chatProvider,
                                ownerId: authProvider.user?.id ?? '',
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (bookingProvider == null && chatProvider == null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        8,
                        horizontalPad,
                        96,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: DailyQuoteCard(
                          quoteText: ownerQuote.text,
                          author: ownerQuote.author,
                          category: ownerQuote.category,
                          dateLabel: ownerQuote.date,
                          isFallback: notificationProvider
                                  ?.isUsingOfflineFallbackQuote ??
                              true,
                          isCompact: isCompact,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildOwnerCard(
    BuildContext context,
    OwnerPgProvider ownerProvider,
    PgModel pg,
  ) {
    final String tag = 'owner_recent_${pg.id}';
    return OwnerPgCard(
      pg: pg,
      heroTag: tag,
      isDeleting: ownerProvider.deletingPgId == pg.id,
      isTogglingStatus: ownerProvider.togglingStatusPgId == pg.id,
      onViewDetails: () => context.push(
        AppRoutes.pgDetailsPath(pg.id, heroTag: tag),
      ),
      onToggleActive: () => _toggleStatus(context, ownerProvider, pg),
      onEdit: () => context.push(AppRoutes.ownerEditPg, extra: pg),
      onDelete: () => _confirmDelete(context, ownerProvider, pg),
    );
  }
}

class _OwnerStatsGrid extends StatelessWidget {
  const _OwnerStatsGrid({
    required this.isCompact,
    required this.isWide,
    required this.totalListings,
    required this.totalFavourites,
    required this.activeListings,
    required this.inactiveListings,
    required this.onNavigateToMyPgs,
    required this.onNavigateToFavourites,
  });

  final bool isCompact;
  final bool isWide;
  final int totalListings;
  final int totalFavourites;
  final int activeListings;
  final int inactiveListings;
  final VoidCallback onNavigateToMyPgs;
  final VoidCallback onNavigateToFavourites;

  @override
  Widget build(BuildContext context) {
    final Widget totalCard = _StatCard(
      title: 'Total PG Listings',
      value: '$totalListings',
      icon: Icons.apartment_rounded,
      accentColor: AppTheme.deepBlue,
      onTap: onNavigateToMyPgs,
    );
    final Widget favCard = _StatCard(
      title: 'Total Favourites',
      value: '$totalFavourites',
      icon: Icons.favorite_rounded,
      accentColor: AppTheme.teal,
      onTap: onNavigateToFavourites,
    );
    final Widget activeCard = _CompactStatusCard(
      label: '$activeListings Active',
      subtitle: 'Visible to seekers',
      icon: Icons.check_circle_outline_rounded,
      color: AppTheme.teal,
      onTap: onNavigateToMyPgs,
    );
    final Widget inactiveCard = _CompactStatusCard(
      label: '$inactiveListings Inactive',
      subtitle: 'Hidden from search',
      icon: Icons.pause_circle_outline_rounded,
      color: const Color(0xFF64748B),
      onTap: onNavigateToMyPgs,
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          totalCard,
          const SizedBox(height: 10),
          favCard,
          const SizedBox(height: 10),
          activeCard,
          const SizedBox(height: 10),
          inactiveCard,
        ],
      );
    }

    if (isWide) {
      return Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: totalCard),
              const SizedBox(width: 12),
              Expanded(child: favCard),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: <Widget>[
                    activeCard,
                    const SizedBox(height: 10),
                    inactiveCard,
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: totalCard),
            const SizedBox(width: 12),
            Expanded(child: favCard),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(child: activeCard),
            const SizedBox(width: 12),
            Expanded(child: inactiveCard),
          ],
        ),
      ],
    );
  }
}

class _OwnerWelcomeBanner extends StatelessWidget {
  const _OwnerWelcomeBanner({
    required this.ownerName,
    required this.isCompact,
    required this.onAddPg,
    this.isWide = false,
  });

  final String ownerName;
  final bool isCompact;
  final bool isWide;
  final VoidCallback onAddPg;

  @override
  Widget build(BuildContext context) {
    final Widget heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Welcome, $ownerName',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontSize: isCompact ? 19 : 21,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Manage your PG accommodations, pricing, and availability.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.86),
            fontSize: 13.5,
          ),
        ),
      ],
    );

    final Widget actionButton = AnimatedPressScale(
      child: FilledButton.icon(
        onPressed: onAddPg,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.deepBlue,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text('Add New PG'),
      ),
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 14 : 16,
        vertical: isCompact ? 12 : 12,
      ),
      decoration: BoxDecoration(
        color: AppTheme.deepBlue,
        borderRadius: BorderRadius.circular(22),
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(child: heading),
                const SizedBox(width: 16),
                actionButton,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                heading,
                const SizedBox(height: 12),
                actionButton,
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
    return AnimatedPressScale(
      enabled: onTap != null,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accentColor, size: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontSize: 22,
                        color: AppTheme.deepBlue,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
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
    return AnimatedPressScale(
      enabled: onTap != null,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: <Widget>[
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 14,
                              color: AppTheme.deepBlue,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
      ),
    );
  }
}

class _OwnerBookingRequestsSection extends StatelessWidget {
  const _OwnerBookingRequestsSection({required this.bookingProvider});

  final BookingProvider bookingProvider;

  Future<void> _openAllBookings(BuildContext context) async {
    await context.push(AppRoutes.ownerBookings);
    if (context.mounted) {
      await bookingProvider.loadOwnerBookings();
    }
  }

  Future<void> _respond(
    BuildContext context,
    BookingModel item, {
    required bool accept,
  }) async {
    if (!item.isPending || bookingProvider.updatingBookingId != null) return;

    final BookingResponseResult? result = await BookingResponseDialog.show(
      context,
      booking: item,
      accept: accept,
    );
    if (result == null || !context.mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await bookingProvider.respondToBooking(
      bookingId: item.id,
      accept: accept,
      ownerResponseNote: result.note,
    );
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (accept
                  ? 'Booking enquiry accepted'
                  : 'Booking enquiry rejected')
              : (bookingProvider.actionError ??
                  'Unable to update booking status'),
        ),
        backgroundColor: ok ? null : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<BookingModel> dashboardBookings =
        bookingProvider.dashboardOwnerBookings;
    final BookingCounts counts = bookingProvider.ownerCounts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Booking Requests',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (counts.pending > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${counts.pending} Pending',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => _openAllBookings(context),
              child: Text(counts.total > 0 ? 'View All (${counts.total})' : 'Open'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (bookingProvider.isLoadingOwnerBookings &&
            bookingProvider.ownerBookings.isEmpty)
          const Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (bookingProvider.ownerBookingsError != null &&
            bookingProvider.ownerBookings.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppTheme.errorColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      bookingProvider.ownerBookingsError!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => bookingProvider.loadOwnerBookings(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        else if (dashboardBookings.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              onTap: () => _openAllBookings(context),
              leading: const CircleAvatar(
                backgroundColor: AppTheme.softTeal,
                child: Icon(Icons.inbox_outlined, color: AppTheme.teal),
              ),
              title: const Text(
                'No booking requests yet',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Seeker booking enquiries for your PGs will appear here.',
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ),
          )
        else
          Column(
            children: <Widget>[
              for (int index = 0;
                  index <
                      (dashboardBookings.length > 3
                          ? 3
                          : dashboardBookings.length);
                  index++) ...<Widget>[
                BookingEnquiryCard(
                  key: ValueKey<String>(
                    'owner_home_booking_${dashboardBookings[index].id}',
                  ),
                  booking: dashboardBookings[index],
                  isOwnerView: true,
                  isUpdating: bookingProvider.updatingBookingId ==
                      dashboardBookings[index].id,
                  onViewPg: dashboardBookings[index].pg.id.isNotEmpty
                      ? () => context.push(
                            AppRoutes.pgDetailsPath(
                              dashboardBookings[index].pg.id,
                            ),
                          )
                      : null,
                  onAccept: dashboardBookings[index].isPending
                      ? () => _respond(
                            context,
                            dashboardBookings[index],
                            accept: true,
                          )
                      : null,
                  onReject: dashboardBookings[index].isPending
                      ? () => _respond(
                            context,
                            dashboardBookings[index],
                            accept: false,
                          )
                      : null,
                ),
                if (index <
                    (dashboardBookings.length > 3
                        ? 2
                        : dashboardBookings.length - 1))
                  const SizedBox(height: 12),
              ],
            ],
          ),
      ],
    );
  }
}

class _OwnerMessagesSection extends StatelessWidget {
  const _OwnerMessagesSection({
    required this.chatProvider,
    required this.ownerId,
  });

  final ChatProvider chatProvider;
  final String ownerId;

  @override
  Widget build(BuildContext context) {
    final int unread = chatProvider.totalUnreadCount;
    final int total = chatProvider.conversations.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Messages',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (unread > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.teal,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$unread Unread',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => context.push(AppRoutes.conversations),
              child: Text(total > 0 ? 'View All ($total)' : 'Open'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: () => context.push(AppRoutes.conversations),
            leading: const CircleAvatar(
              backgroundColor: AppTheme.softTeal,
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                color: AppTheme.deepBlue,
              ),
            ),
            title: Text(
              total == 0
                  ? 'No messages yet'
                  : (unread > 0
                      ? 'You have $unread unread message${unread == 1 ? '' : 's'}'
                      : '$total active conversation${total == 1 ? '' : 's'}'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              total > 0
                  ? '${chatProvider.conversations.first.counterpartFor(ownerId).name} • ${chatProvider.conversations.first.pg.pgName}'
                  : 'Chats started by PG seekers on your listings will appear here.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
          ),
        ),
      ],
    );
  }
}
