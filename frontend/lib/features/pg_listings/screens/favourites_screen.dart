import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../models/pg_model.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import '../widgets/pg_card.dart';
import '../widgets/pg_state_views.dart';

class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({
    super.key,
    required this.onBrowsePgs,
  });

  final VoidCallback onBrowsePgs;

  @override
  Widget build(BuildContext context) {
    final FavouriteProvider favProvider = context.watch<FavouriteProvider>();
    final PgProvider pgProvider = context.watch<PgProvider>();
    final List<PgModel> favourites = favProvider.favouritePgs;

    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double horizontalPad =
              Responsive.horizontalPadding(constraints.maxWidth);
          final bool isCompact = Responsive.isCompact(constraints.maxWidth);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  isCompact ? 12 : 16,
                  horizontalPad,
                  12,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'Favourites',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontSize: isCompact ? 22 : 24),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        TextButton.icon(
                          onPressed: () => context.push(AppRoutes.comparePg),
                          icon: const Icon(
                            Icons.compare_arrows_rounded,
                            size: 18,
                          ),
                          label: Text(
                            pgProvider.comparePgs.isNotEmpty
                                ? 'Compare (${pgProvider.comparePgs.length})'
                                : 'Compare',
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh Favourites',
                          onPressed: favProvider.isLoading
                              ? null
                              : () => favProvider.loadFavourites(),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _buildBody(context, favProvider, pgProvider, favourites),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    FavouriteProvider favProvider,
    PgProvider pgProvider,
    List<PgModel> favourites,
  ) {
    if (favProvider.isLoading) {
      return const PgLoadingView(message: 'Loading your favourite PGs...');
    }

    if (favProvider.errorMessage != null && favourites.isEmpty) {
      return PgErrorView(
        message: favProvider.errorMessage!,
        onRetry: () => favProvider.loadFavourites(),
      );
    }

    if (favourites.isEmpty) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          return RefreshIndicator(
            onRefresh: () => favProvider.loadFavourites(),
            child: ListView(
              children: <Widget>[
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Center(
                    child: PgEmptyView(
                      icon: Icons.favorite_border_rounded,
                      title: 'No favourite PGs yet',
                      subtitle:
                          'Tap the heart icon on any PG card to save it here for quick access.',
                      actionLabel: 'Browse PGs',
                      onAction: onBrowsePgs,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () => favProvider.loadFavourites(),
      child: ResponsiveCardListView(
        itemCount: favourites.length,
        itemBuilder: (BuildContext context, int index) {
          final PgModel pg = favourites[index];
          return PgCard(
            pg: pg,
            isFavourite: true,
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
            onToggleFavourite: () async {
              final ScaffoldMessengerState messenger =
                  ScaffoldMessenger.of(context);
              final bool ok = await favProvider.toggleFavourite(pg);
              if (!ok && favProvider.errorMessage != null) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(favProvider.errorMessage!),
                    backgroundColor: AppTheme.errorColor,
                  ),
                );
              }
            },
            onViewDetails: () => context.push(AppRoutes.pgDetailsPath(pg.id)),
          );
        },
      ),
    );
  }
}
