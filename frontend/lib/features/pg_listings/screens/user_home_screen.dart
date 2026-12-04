import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/error_banner.dart';
import '../../auth/providers/auth_provider.dart';
import '../../chat/providers/chat_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../notifications/services/notification_service.dart';
import '../../notifications/widgets/daily_quote_card.dart';
import '../../pg_map/providers/pg_map_provider.dart';
import '../models/location_preset.dart';
import '../models/pg_filter_model.dart';
import '../models/pg_model.dart';
import '../models/recommendation_model.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import '../widgets/location_picker_sheet.dart';
import '../widgets/pg_card.dart';
import '../widgets/pg_filter_sheet.dart';
import '../widgets/pg_state_views.dart';
import '../widgets/recommendation_preferences_sheet.dart';
import '../widgets/recommended_pg_card.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({
    super.key,
    required this.onNavigateToAllPgs,
    this.onNavigateToProfile,
  });

  final VoidCallback onNavigateToAllPgs;
  final VoidCallback? onNavigateToProfile;

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openLocationPicker(PgProvider pgProvider) async {
    final PgMapProvider mapProvider = context.read<PgMapProvider>();
    final SelectedLocation? selected =
        await showModalBottomSheet<SelectedLocation>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LocationPickerSheet(
        currentLocation: pgProvider.selectedLocation,
        onUseCurrentLocation: () async {
          final SelectedLocation? loc =
              await mapProvider.detectCurrentLocationOnly();
          if (loc == null && mounted && mapProvider.locationMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(mapProvider.locationMessage!)),
            );
          }
          return loc;
        },
      ),
    );

    if (selected != null && mounted) {
      await pgProvider.updateLocation(selected);
      if (selected.hasCoordinates) {
        await mapProvider.setManualLocation(selected);
      }
    }
  }

  Future<void> _openFilterSheet(PgProvider pgProvider) async {
    final PgFilter? updated = await showModalBottomSheet<PgFilter>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PgFilterSheet(initialFilter: pgProvider.filter),
    );

    if (updated != null && mounted) {
      await pgProvider.applyFilters(updated);
      widget.onNavigateToAllPgs();
    }
  }

  Future<void> _openRecommendationPreferences(PgProvider pgProvider) async {
    final bool? updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RecommendationPreferencesSheet(
        initialPreferences: pgProvider.recommendationPreferences,
        currentAreaLocation: pgProvider.selectedLocation,
        onSave: (RecommendationPreferences prefs) async {
          final bool ok = await pgProvider.saveRecommendationPreferences(prefs);
          return ok
              ? null
              : (pgProvider.preferencesError ??
                  'Could not save preferences. Please try again.');
        },
        onReset: () async {
          final bool ok = await pgProvider.resetRecommendationPreferences();
          return ok
              ? null
              : (pgProvider.preferencesError ??
                  'Could not reset preferences. Please try again.');
        },
      ),
    );

    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Smart recommendations updated to your preferences.'),
        ),
      );
    }
  }

  Future<void> _submitSearch(PgProvider pgProvider, String query) async {
    await pgProvider.updateSearchQuery(query);
    if (mounted) {
      widget.onNavigateToAllPgs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final PgProvider pgProvider = context.watch<PgProvider>();
    final FavouriteProvider favProvider = context.watch<FavouriteProvider>();
    final NotificationProvider notificationProvider =
        context.watch<NotificationProvider>();
    int unreadMessages = 0;
    try {
      unreadMessages = context.watch<ChatProvider>().totalUnreadCount;
    } catch (_) {}
    final String userName = authProvider.user?.name ?? 'Guest';
    final DailyQuoteInfo dailyQuote = notificationProvider.effectiveDailyQuote;

    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          final double horizontalPad = Responsive.horizontalPadding(width);
          final double sectionGap = Responsive.sectionSpacing(width);
          final bool isCompact = Responsive.isCompact(width);

          return RefreshIndicator(
            onRefresh: () async {
              await Future.wait<void>(<Future<void>>[
                pgProvider.loadHomeData(),
                notificationProvider.loadNotifications(),
              ]);
            },
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: <Widget>[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      isCompact ? 10 : 12,
                      horizontalPad,
                      8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        FadeSlideEntrance(
                          child: _WelcomeLocationHeader(
                            userName: userName,
                            locationLabel: pgProvider.selectedLocation.label,
                            compareCount: pgProvider.comparePgs.length,
                            isCompact: isCompact,
                            onChangeLocation: () =>
                                _openLocationPicker(pgProvider),
                            onOpenCompare: () =>
                                context.push(AppRoutes.comparePg),
                            onOpenNotifications: () =>
                                context.push(AppRoutes.notifications),
                            onOpenProfile: widget.onNavigateToProfile,
                          ),
                        ),
                        SizedBox(height: isCompact ? 10 : 12),
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 50),
                          child: _HomeSearchBar(
                            controller: _searchController,
                            activeFilterCount:
                                pgProvider.filter.activeFilterCount,
                            isCompact: isCompact,
                            onSubmitted: (String value) =>
                                _submitSearch(pgProvider, value),
                            onOpenFilters: () => _openFilterSheet(pgProvider),
                            onOpenMap: () => context.push(AppRoutes.pgMap),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 80),
                          child: _HomeQuickActionsRow(
                            onBrowseAllPgs: widget.onNavigateToAllPgs,
                            onOpenMap: () => context.push(AppRoutes.pgMap),
                            onOpenBookings: () =>
                                context.push(AppRoutes.myBookings),
                            onOpenMessages: () =>
                                context.push(AppRoutes.conversations),
                            unreadMessages: unreadMessages,
                            onOpenProfile: widget.onNavigateToProfile,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 110),
                          child: DailyQuoteCard(
                            quoteText: dailyQuote.text,
                            author: dailyQuote.author,
                            category: dailyQuote.category,
                            dateLabel: dailyQuote.date,
                            isFallback: notificationProvider
                                .isUsingOfflineFallbackQuote,
                            isCompact: isCompact,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (pgProvider.isLoadingHome)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: PgLoadingView(),
                  )
                else if (pgProvider.homeError != null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: PgErrorView(
                      message: pgProvider.homeError!,
                      onRetry: () => pgProvider.loadHomeData(),
                    ),
                  )
                else if (pgProvider.nearbyPgs.isEmpty &&
                    pgProvider.recentPgs.isEmpty &&
                    pgProvider.smartRecommendations.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: PgEmptyView(
                      icon: Icons.home_work_outlined,
                      title: 'No PG listings available yet',
                      subtitle:
                          'Listings added by PG owners will appear here automatically.',
                      actionLabel: 'Refresh',
                      onAction: () => pgProvider.loadHomeData(),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 24),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate(<Widget>[
                        if (pgProvider.homeError != null)
                          Padding(
                            padding:
                                EdgeInsets.symmetric(horizontal: horizontalPad),
                            child: ErrorBanner(message: pgProvider.homeError!),
                          ),
                        _PgHorizontalSection(
                          sectionKey: 'nearby',
                          title: 'Nearby PG Listings',
                          subtitle:
                              'Around ${pgProvider.selectedLocation.label}',
                          pgs: pgProvider.nearbyPgs,
                          emptyMessage:
                              'No nearby PGs found within 15 km of this location.',
                          pgProvider: pgProvider,
                          favProvider: favProvider,
                          horizontalPadding: horizontalPad,
                          availableWidth: width,
                          onSeeAll: widget.onNavigateToAllPgs,
                        ),
                        SizedBox(height: sectionGap),
                        _PgHorizontalSection(
                          sectionKey: 'recent',
                          title: 'Recently Added',
                          subtitle: 'Fresh listings from verified owners',
                          pgs: pgProvider.recentPgs,
                          emptyMessage: 'No recently added PG listings yet.',
                          pgProvider: pgProvider,
                          favProvider: favProvider,
                          horizontalPadding: horizontalPad,
                          availableWidth: width,
                          onSeeAll: widget.onNavigateToAllPgs,
                        ),
                        SizedBox(height: sectionGap),
                        _SmartRecommendationsSection(
                          pgProvider: pgProvider,
                          favProvider: favProvider,
                          horizontalPadding: horizontalPad,
                          availableWidth: width,
                          onEditPreferences: () =>
                              _openRecommendationPreferences(pgProvider),
                          onSeeAll: widget.onNavigateToAllPgs,
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _WelcomeLocationHeader extends StatelessWidget {
  const _WelcomeLocationHeader({
    required this.userName,
    required this.locationLabel,
    required this.compareCount,
    required this.isCompact,
    required this.onChangeLocation,
    required this.onOpenCompare,
    required this.onOpenNotifications,
    this.onOpenProfile,
  });

  final String userName;
  final String locationLabel;
  final int compareCount;
  final bool isCompact;
  final VoidCallback onChangeLocation;
  final VoidCallback onOpenCompare;
  final VoidCallback onOpenNotifications;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final List<Widget> actionButtons = <Widget>[
      if (onOpenProfile != null)
        IconButton(
          tooltip: 'My Profile',
          onPressed: onOpenProfile,
          style: IconButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.18),
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.person_outline_rounded, size: 20),
        ),
      IconButton(
        tooltip: 'Notifications',
        onPressed: onOpenNotifications,
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.18),
          visualDensity: VisualDensity.compact,
        ),
        icon: const Icon(Icons.notifications_outlined, size: 20),
      ),
      TextButton.icon(
        onPressed: onOpenCompare,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.18),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 34),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.compare_arrows_rounded, size: 16),
        label: Text(
          compareCount > 0 ? 'Compare ($compareCount)' : 'Compare',
          style: const TextStyle(fontSize: 12.5),
        ),
      ),
    ];

    return Container(
      padding: EdgeInsets.all(isCompact ? 12 : 14),
      decoration: BoxDecoration(
        color: AppTheme.deepBlue,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              if (box.maxWidth < 340) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Welcome, $userName',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isCompact ? 20 : 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actionButtons,
                    ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Welcome, $userName',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isCompact ? 20 : 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actionButtons,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            'Find comfortable PG stays tailored for you',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.location_on_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    locationLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onChangeLocation,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 32),
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Change',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSearchBar extends StatelessWidget {
  const _HomeSearchBar({
    required this.controller,
    required this.activeFilterCount,
    required this.isCompact,
    required this.onSubmitted,
    required this.onOpenFilters,
    required this.onOpenMap,
  });

  final TextEditingController controller;
  final int activeFilterCount;
  final bool isCompact;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onOpenFilters;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final double btnWidth = isCompact ? 44 : 48;

    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onSubmitted: onSubmitted,
            decoration: InputDecoration(
              hintText: 'Search PG name, area, amenities...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                tooltip: 'Search',
                onPressed: () => onSubmitted(controller.text),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Badge(
          isLabelVisible: activeFilterCount > 0,
          label: Text('$activeFilterCount'),
          child: IconButton.filledTonal(
            tooltip: 'Filters',
            onPressed: onOpenFilters,
            style: IconButton.styleFrom(
              minimumSize: Size(btnWidth, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              backgroundColor: AppTheme.softTeal,
              foregroundColor: AppTheme.deepBlue,
            ),
            icon: const Icon(Icons.tune_rounded),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: 'Map View',
          onPressed: onOpenMap,
          style: IconButton.styleFrom(
            minimumSize: Size(btnWidth, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            backgroundColor: AppTheme.deepBlue,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.map_outlined),
        ),
      ],
    );
  }
}

class _HomeQuickActionsRow extends StatelessWidget {
  const _HomeQuickActionsRow({
    required this.onBrowseAllPgs,
    required this.onOpenMap,
    required this.onOpenBookings,
    required this.onOpenMessages,
    this.unreadMessages = 0,
    this.onOpenProfile,
  });

  final VoidCallback onBrowseAllPgs;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenBookings;
  final VoidCallback onOpenMessages;
  final int unreadMessages;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        ActionChip(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          avatar: const Icon(
            Icons.apartment_rounded,
            size: 16,
            color: AppTheme.deepBlue,
          ),
          label: const Text('All PGs'),
          backgroundColor: AppTheme.softTeal,
          side: BorderSide.none,
          onPressed: onBrowseAllPgs,
        ),
        ActionChip(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          avatar: const Icon(
            Icons.explore_outlined,
            size: 16,
            color: AppTheme.deepBlue,
          ),
          label: const Text('Explore Map'),
          backgroundColor: AppTheme.softTeal,
          side: BorderSide.none,
          onPressed: onOpenMap,
        ),
        ActionChip(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          avatar: const Icon(
            Icons.event_note_outlined,
            size: 16,
            color: AppTheme.deepBlue,
          ),
          label: const Text('My Enquiries'),
          backgroundColor: AppTheme.softTeal,
          side: BorderSide.none,
          onPressed: onOpenBookings,
        ),
        ActionChip(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          avatar: const Icon(
            Icons.chat_bubble_outline_rounded,
            size: 16,
            color: AppTheme.deepBlue,
          ),
          label: Text(
            unreadMessages > 0 ? 'Messages ($unreadMessages)' : 'Messages',
          ),
          backgroundColor: AppTheme.softTeal,
          side: BorderSide.none,
          onPressed: onOpenMessages,
        ),
        if (onOpenProfile != null)
          ActionChip(
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            avatar: const Icon(
              Icons.person_outline_rounded,
              size: 16,
              color: AppTheme.deepBlue,
            ),
            label: const Text('Profile'),
            backgroundColor: AppTheme.softTeal,
            side: BorderSide.none,
            onPressed: onOpenProfile,
          ),
      ],
    );
  }
}

class _PgHorizontalSection extends StatelessWidget {
  const _PgHorizontalSection({
    required this.sectionKey,
    required this.title,
    required this.subtitle,
    required this.pgs,
    required this.emptyMessage,
    required this.pgProvider,
    required this.favProvider,
    required this.horizontalPadding,
    required this.availableWidth,
    required this.onSeeAll,
  });

  final String sectionKey;
  final String title;
  final String subtitle;
  final List<PgModel> pgs;
  final String emptyMessage;
  final PgProvider pgProvider;
  final FavouriteProvider favProvider;
  final double horizontalPadding;
  final double availableWidth;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final double cardWidth = Responsive.horizontalCardWidth(availableWidth);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onSeeAll,
                child: const Text('See All'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (pgs.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.teal,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        emptyMessage,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int index = 0; index < pgs.length; index++) ...<Widget>[
                  SizedBox(
                    width: cardWidth,
                    child: FadeSlideEntrance(
                      delay: Duration(
                        milliseconds: 40 * index.clamp(0, 5),
                      ),
                      child: PgCard(
                        pg: pgs[index],
                        compact: true,
                        heroTag: 'home_${sectionKey}_${pgs[index].id}',
                        isFavourite: favProvider.isFavourite(pgs[index].id),
                        isCompared:
                            pgProvider.isSelectedForCompare(pgs[index].id),
                        onToggleCompare: () {
                          final bool ok = pgProvider.toggleCompare(pgs[index]);
                          if (!ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'You can compare up to ${PgProvider.maxComparePgs} PG listings at a time.',
                                ),
                              ),
                            );
                          }
                        },
                        onToggleFavourite: () =>
                            favProvider.toggleFavourite(pgs[index]),
                        onViewDetails: () => context.push(
                          AppRoutes.pgDetailsPath(
                            pgs[index].id,
                            heroTag: 'home_${sectionKey}_${pgs[index].id}',
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (index < pgs.length - 1) const SizedBox(width: 14),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _SmartRecommendationsSection extends StatelessWidget {
  const _SmartRecommendationsSection({
    required this.pgProvider,
    required this.favProvider,
    required this.horizontalPadding,
    required this.availableWidth,
    required this.onEditPreferences,
    required this.onSeeAll,
  });

  final PgProvider pgProvider;
  final FavouriteProvider favProvider;
  final double horizontalPadding;
  final double availableWidth;
  final VoidCallback onEditPreferences;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final List<RecommendedPg> recommendations = pgProvider.smartRecommendations;
    final RecommendationPreferences prefs = pgProvider.recommendationPreferences;
    final List<String> prefChips = prefs.summaryChips;
    final double cardWidth = Responsive.horizontalCardWidth(
      availableWidth,
      isRecommended: true,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'Recommended for You',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.softTeal,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Smart Match',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.deepBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      prefs.hasAnyPreference
                          ? 'Ranked by relevance to your saved preferences'
                          : 'Personalized matches based on location and availability',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onEditPreferences,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(
                  prefs.activePreferenceCount > 0
                      ? 'Prefs (${prefs.activePreferenceCount})'
                      : 'Preferences',
                ),
              ),
            ],
          ),
        ),
        if (prefChips.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              children: <Widget>[
                for (int index = 0; index < prefChips.length; index++) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Text(
                      prefChips[index],
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.deepBlue,
                      ),
                    ),
                  ),
                  if (index < prefChips.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (pgProvider.isLoadingRecommendations)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 24,
            ),
            child: const Center(child: CircularProgressIndicator()),
          )
        else if (pgProvider.recommendationsError != null &&
            recommendations.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppTheme.errorColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        pgProvider.recommendationsError!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => pgProvider.refreshRecommendations(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (recommendations.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.auto_awesome_outlined,
                          color: AppTheme.teal,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            prefs.hasAnyPreference
                                ? 'No active PGs match all saved preferences right now.'
                                : 'No smart recommendations available yet.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        OutlinedButton(
                          onPressed: onEditPreferences,
                          child: const Text('Update Preferences'),
                        ),
                        TextButton(
                          onPressed: onSeeAll,
                          child: const Text('Browse All PGs'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int index = 0;
                    index < recommendations.length;
                    index++) ...<Widget>[
                  SizedBox(
                    width: cardWidth,
                    child: FadeSlideEntrance(
                      delay: Duration(
                        milliseconds: 40 * index.clamp(0, 5),
                      ),
                      child: RecommendedPgCard(
                        recommendation: recommendations[index],
                        heroTag: 'home_rec_${recommendations[index].pg.id}',
                        isFavourite:
                            favProvider.isFavourite(recommendations[index].pg.id),
                        isCompared: pgProvider
                            .isSelectedForCompare(recommendations[index].pg.id),
                        onToggleCompare: () {
                          final bool ok =
                              pgProvider.toggleCompare(recommendations[index].pg);
                          if (!ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'You can compare up to ${PgProvider.maxComparePgs} PG listings at a time.',
                                ),
                              ),
                            );
                          }
                        },
                        onToggleFavourite: () => favProvider
                            .toggleFavourite(recommendations[index].pg),
                        onViewDetails: () => context.push(
                          AppRoutes.pgDetailsPath(
                            recommendations[index].pg.id,
                            heroTag: 'home_rec_${recommendations[index].pg.id}',
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (index < recommendations.length - 1)
                    const SizedBox(width: 14),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
