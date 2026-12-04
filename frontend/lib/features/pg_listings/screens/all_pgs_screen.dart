import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../models/pg_filter_model.dart';
import '../models/pg_model.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import '../widgets/pg_card.dart';
import '../widgets/pg_filter_sheet.dart';
import '../widgets/pg_state_views.dart';

class AllPgsScreen extends StatefulWidget {
  const AllPgsScreen({super.key});

  @override
  State<AllPgsScreen> createState() => _AllPgsScreenState();
}

class _AllPgsScreenState extends State<AllPgsScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<PgProvider>().filter.search,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFilterSheet(PgProvider pgProvider) async {
    final PgFilter? next = await showModalBottomSheet<PgFilter>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PgFilterSheet(initialFilter: pgProvider.filter),
    );

    if (next != null && mounted) {
      await pgProvider.applyFilters(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PgProvider pgProvider = context.watch<PgProvider>();
    final FavouriteProvider favProvider = context.watch<FavouriteProvider>();
    final PgFilter filter = pgProvider.filter;

    if (_searchController.text != filter.search &&
        !FocusScope.of(context).hasFocus) {
      _searchController.text = filter.search;
    }

    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double horizontalPad =
              Responsive.horizontalPadding(constraints.maxWidth);
          final bool isCompact = Responsive.isCompact(constraints.maxWidth);

          return Column(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  isCompact ? 12 : 16,
                  horizontalPad,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'All PG Listings',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontSize: isCompact ? 22 : 24),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (pgProvider.comparePgs.isNotEmpty)
                              TextButton.icon(
                                onPressed: () =>
                                    context.push(AppRoutes.comparePg),
                                icon: const Icon(
                                  Icons.compare_arrows_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  'Compare (${pgProvider.comparePgs.length})',
                                ),
                              ),
                            PopupMenuButton<String>(
                              tooltip: 'Sort listings',
                              initialValue: filter.sort,
                              onSelected: (String sort) =>
                                  pgProvider.applyFilters(
                                filter.copyWith(sort: sort),
                              ),
                              itemBuilder: (_) =>
                                  const <PopupMenuEntry<String>>[
                                PopupMenuItem<String>(
                                  value: 'newest',
                                  child: Text('Newest First'),
                                ),
                                PopupMenuItem<String>(
                                  value: 'rent_asc',
                                  child: Text('Rent: Low to High'),
                                ),
                                PopupMenuItem<String>(
                                  value: 'rent_desc',
                                  child: Text('Rent: High to Low'),
                                ),
                              ],
                              child: const Chip(
                                avatar: Icon(Icons.sort_rounded, size: 18),
                                label: Text('Sort'),
                                backgroundColor: AppTheme.softTeal,
                                side: BorderSide.none,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: pgProvider.updateSearchQuery,
                            decoration: InputDecoration(
                              hintText: 'Search by PG name, area, features...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _searchController.clear();
                                        pgProvider.updateSearchQuery('');
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Badge(
                          isLabelVisible: filter.activeFilterCount > 0,
                          label: Text('${filter.activeFilterCount}'),
                          child: IconButton.filledTonal(
                            tooltip: 'Filters',
                            onPressed: () => _openFilterSheet(pgProvider),
                            style: IconButton.styleFrom(
                              minimumSize: Size(isCompact ? 46 : 52, 52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              backgroundColor: AppTheme.softTeal,
                              foregroundColor: AppTheme.deepBlue,
                            ),
                            icon: const Icon(Icons.tune_rounded),
                          ),
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: filter.hasAnyFilter
                          ? Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  if (filter.location.isNotEmpty)
                                    _activeChip('Area: ${filter.location}'),
                                  if (filter.minRent != null ||
                                      filter.maxRent != null)
                                    _activeChip(
                                      'Rent: ₹${filter.minRent ?? 0} - ₹${filter.maxRent ?? 'Any'}',
                                    ),
                                  if (filter.genderType != null)
                                    _activeChip('For: ${filter.genderType}'),
                                  if (filter.roomType != null)
                                    _activeChip(filter.roomType!),
                                  if (filter.food != null)
                                    _activeChip(
                                      filter.food == 'with_food'
                                          ? 'With Food'
                                          : 'No Food',
                                    ),
                                  if (filter.sharing != null)
                                    _activeChip('${filter.sharing} Sharing'),
                                  TextButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      pgProvider.clearFilters();
                                    },
                                    child: const Text('Clear All'),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _buildBody(pgProvider, favProvider),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _activeChip(String label) {
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      backgroundColor: AppTheme.softTeal,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildBody(PgProvider pgProvider, FavouriteProvider favProvider) {
    if (pgProvider.isLoadingList) {
      return const PgLoadingView();
    }

    if (pgProvider.listError != null) {
      return PgErrorView(
        message: pgProvider.listError!,
        onRetry: () => pgProvider.loadAllPgs(),
      );
    }

    final List<PgModel> pgs = pgProvider.allPgs;
    if (pgs.isEmpty) {
      return PgEmptyView(
        icon: Icons.search_off_rounded,
        title: 'No matching PG listings',
        subtitle: pgProvider.filter.hasAnyFilter
            ? 'Try adjusting your search or filter criteria.'
            : 'No PG accommodations have been listed yet.',
        actionLabel:
            pgProvider.filter.hasAnyFilter ? 'Clear Filters' : 'Refresh',
        onAction: () {
          if (pgProvider.filter.hasAnyFilter) {
            _searchController.clear();
            pgProvider.clearFilters();
          } else {
            pgProvider.loadAllPgs();
          }
        },
      );
    }

    final bool showPaginationFooter =
        pgProvider.hasMorePgs || pgProvider.isLoadingMore;

    final Widget? footer = !showPaginationFooter
        ? null
        : (pgProvider.isLoadingMore
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            : OutlinedButton.icon(
                onPressed: () => pgProvider.loadMorePgs(),
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('Load More PGs'),
              ));

    return RefreshIndicator(
      onRefresh: () => pgProvider.loadAllPgs(),
      child: ResponsiveCardListView(
        itemCount: pgs.length,
        footer: footer,
        itemBuilder: (BuildContext context, int index) {
          final PgModel pg = pgs[index];
          return FadeSlideEntrance(
            delay: Duration(milliseconds: 35 * index.clamp(0, 6)),
            child: PgCard(
              pg: pg,
              heroTag: 'all_pgs_${pg.id}',
              isFavourite: favProvider.isFavourite(pg.id),
              isCompared: pgProvider.isSelectedForCompare(pg.id),
              onToggleCompare: () {
                final bool ok = pgProvider.toggleCompare(pg);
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
              onToggleFavourite: () => favProvider.toggleFavourite(pg),
              onViewDetails: () => context.push(
                AppRoutes.pgDetailsPath(
                  pg.id,
                  heroTag: 'all_pgs_${pg.id}',
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
