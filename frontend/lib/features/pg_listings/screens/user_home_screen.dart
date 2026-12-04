import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_banner.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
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
    final String userName = authProvider.user?.name ?? 'Guest';
    final String? dailyQuoteText = notificationProvider.dailyQuoteText;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await Future.wait<void>(<Future<void>>[
            pgProvider.loadHomeData(),
            notificationProvider.loadNotifications(),
          ]);
        },
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _WelcomeLocationHeader(
                      userName: userName,
                      locationLabel: pgProvider.selectedLocation.label,
                      compareCount: pgProvider.comparePgs.length,
                      onChangeLocation: () => _openLocationPicker(pgProvider),
                      onOpenCompare: () => context.push(AppRoutes.comparePg),
                      onOpenNotifications: () =>
                          context.push(AppRoutes.notifications),
                      onOpenProfile: widget.onNavigateToProfile,
                    ),
                    const SizedBox(height: 18),
                    _HomeSearchBar(
                      controller: _searchController,
                      activeFilterCount: pgProvider.filter.activeFilterCount,
                      onSubmitted: (String value) =>
                          _submitSearch(pgProvider, value),
                      onOpenFilters: () => _openFilterSheet(pgProvider),
                      onOpenMap: () => context.push(AppRoutes.pgMap),
                    ),
                    const SizedBox(height: 12),
                    _HomeQuickActionsRow(
                      onBrowseAllPgs: widget.onNavigateToAllPgs,
                      onOpenMap: () => context.push(AppRoutes.pgMap),
                      onOpenProfile: widget.onNavigateToProfile,
                    ),
                    const SizedBox(height: 14),
                    _DailyQuoteBanner(
                      quoteText: dailyQuoteText,
                      author: notificationProvider.dailyQuoteAuthor,
                      category: notificationProvider.dailyQuoteCategory,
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
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: ErrorBanner(message: pgProvider.homeError!),
                      ),
                    _PgHorizontalSection(
                      title: 'Nearby PG Listings',
                      subtitle: 'Around ${pgProvider.selectedLocation.label}',
                      pgs: pgProvider.nearbyPgs,
                      emptyMessage:
                          'No nearby PGs found within 15 km of this location.',
                      pgProvider: pgProvider,
                      favProvider: favProvider,
                      onSeeAll: widget.onNavigateToAllPgs,
                    ),
                    const SizedBox(height: 20),
                    _PgHorizontalSection(
                      title: 'Recently Added',
                      subtitle: 'Fresh listings from verified owners',
                      pgs: pgProvider.recentPgs,
                      emptyMessage: 'No recently added PG listings yet.',
                      pgProvider: pgProvider,
                      favProvider: favProvider,
                      onSeeAll: widget.onNavigateToAllPgs,
                    ),
                    const SizedBox(height: 20),
                    _SmartRecommendationsSection(
                      pgProvider: pgProvider,
                      favProvider: favProvider,
                      onEditPreferences: () =>
                          _openRecommendationPreferences(pgProvider),
                      onSeeAll: widget.onNavigateToAllPgs,
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeLocationHeader extends StatelessWidget {
  const _WelcomeLocationHeader({
    required this.userName,
    required this.locationLabel,
    required this.compareCount,
    required this.onChangeLocation,
    required this.onOpenCompare,
    required this.onOpenNotifications,
    this.onOpenProfile,
  });

  final String userName;
  final String locationLabel;
  final int compareCount;
  final VoidCallback onChangeLocation;
  final VoidCallback onOpenCompare;
  final VoidCallback onOpenNotifications;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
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
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Welcome, $userName',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onOpenProfile != null) ...<Widget>[
                IconButton(
                  tooltip: 'My Profile',
                  onPressed: onOpenProfile,
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                  ),
                  icon: const Icon(Icons.person_outline_rounded, size: 20),
                ),
                const SizedBox(width: 4),
              ],
              IconButton(
                tooltip: 'Notifications',
                onPressed: onOpenNotifications,
                style: IconButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                ),
                icon: const Icon(Icons.notifications_outlined, size: 20),
              ),
              const SizedBox(width: 6),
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
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Find comfortable PG stays tailored for you',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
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
    required this.onSubmitted,
    required this.onOpenFilters,
    required this.onOpenMap,
  });

  final TextEditingController controller;
  final int activeFilterCount;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onOpenFilters;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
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
              minimumSize: const Size(48, 52),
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
            minimumSize: const Size(48, 52),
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
    this.onOpenProfile,
  });

  final VoidCallback onBrowseAllPgs;
  final VoidCallback onOpenMap;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        ActionChip(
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
        if (onOpenProfile != null)
          ActionChip(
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

class _DailyQuoteBanner extends StatelessWidget {
  const _DailyQuoteBanner({
    required this.quoteText,
    this.author,
    this.category,
  });

  final String? quoteText;
  final String? author;
  final String? category;

  @override
  Widget build(BuildContext context) {
    final bool hasQuote = quoteText != null && quoteText!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softTeal,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.teal.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.auto_awesome_rounded,
            color: AppTheme.teal,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Daily Motivation',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppTheme.deepBlue,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (hasQuote &&
                        category != null &&
                        category!.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          category!,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepBlue,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  hasQuote
                      ? quoteText!
                      : 'No daily motivational quote available yet. Pull down to refresh.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: hasQuote
                            ? AppTheme.textPrimary
                            : AppTheme.textSecondary,
                      ),
                ),
                if (hasQuote &&
                    author != null &&
                    author!.isNotEmpty &&
                    !quoteText!.contains(author!)) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    '— $author',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PgHorizontalSection extends StatelessWidget {
  const _PgHorizontalSection({
    required this.title,
    required this.subtitle,
    required this.pgs,
    required this.emptyMessage,
    required this.pgProvider,
    required this.favProvider,
    required this.onSeeAll,
  });

  final String title;
  final String subtitle;
  final List<PgModel> pgs;
  final String emptyMessage;
  final PgProvider pgProvider;
  final FavouriteProvider favProvider;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int index = 0; index < pgs.length; index++) ...<Widget>[
                  SizedBox(
                    width: 286,
                    child: PgCard(
                      pg: pgs[index],
                      compact: true,
                      isFavourite: favProvider.isFavourite(pgs[index].id),
                      isCompared: pgProvider.isSelectedForCompare(pgs[index].id),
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
                      onViewDetails: () =>
                          context.push(AppRoutes.pgDetailsPath(pgs[index].id)),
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
    required this.onEditPreferences,
    required this.onSeeAll,
  });

  final PgProvider pgProvider;
  final FavouriteProvider favProvider;
  final VoidCallback onEditPreferences;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final List<RecommendedPg> recommendations = pgProvider.smartRecommendations;
    final RecommendationPreferences prefs = pgProvider.recommendationPreferences;
    final List<String> prefChips = prefs.summaryChips;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          'Recommended for You',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(width: 8),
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
                    const SizedBox(height: 2),
                    Text(
                      prefs.hasAnyPreference
                          ? 'Ranked by relevance to your saved preferences'
                          : 'Personalized matches based on location and availability',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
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
          SizedBox(
            height: 30,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: prefChips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, int index) => Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (pgProvider.isLoadingRecommendations)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (pgProvider.recommendationsError != null &&
            recommendations.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int index = 0;
                    index < recommendations.length;
                    index++) ...<Widget>[
                  SizedBox(
                    width: 294,
                    child: RecommendedPgCard(
                      recommendation: recommendations[index],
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
                        AppRoutes.pgDetailsPath(recommendations[index].pg.id),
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
