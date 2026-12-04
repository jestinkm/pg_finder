import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../pg_listings/models/pg_model.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../providers/owner_pg_provider.dart';

/// Displays aggregate favourite counts per PG and overall favourite totals
/// for the authenticated owner without exposing any seeker personal data.
class OwnerFavouritesScreen extends StatelessWidget {
  const OwnerFavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final OwnerPgProvider ownerProvider = context.watch<OwnerPgProvider>();
    final List<PgModel> sortedListings = List<PgModel>.from(
      ownerProvider.listings,
    )..sort(
        (PgModel a, PgModel b) =>
            b.favouritesCount.compareTo(a.favouritesCount),
      );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favourites Summary'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh Counts',
            onPressed: ownerProvider.isLoading
                ? null
                : () => ownerProvider.loadMyListings(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ownerProvider.loadMyListings(),
          child: _buildBody(context, ownerProvider, sortedListings),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    OwnerPgProvider ownerProvider,
    List<PgModel> sortedListings,
  ) {
    if (ownerProvider.isLoading && ownerProvider.listings.isEmpty) {
      return const PgLoadingView(message: 'Loading favourite statistics...');
    }

    if (ownerProvider.errorMessage != null && ownerProvider.listings.isEmpty) {
      return PgErrorView(
        message: ownerProvider.errorMessage!,
        onRetry: () => ownerProvider.loadMyListings(),
      );
    }

    if (sortedListings.isEmpty) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          return ListView(
            children: <Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                  child: PgEmptyView(
                    icon: Icons.favorite_border_rounded,
                    title: 'No PG listings yet',
                    subtitle:
                        'Add a PG listing to track how many seekers favourite your properties.',
                    actionLabel: 'Add New PG',
                    onAction: () => context.push(AppRoutes.ownerAddPg),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double horizontalPad =
            Responsive.horizontalPadding(constraints.maxWidth);
        final bool isCompact = Responsive.isCompact(constraints.maxWidth);

        return ListView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 12, horizontalPad, 28),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    FadeSlideEntrance(
                      child: Container(
                        padding: EdgeInsets.all(isCompact ? 16 : 20),
                        decoration: BoxDecoration(
                          color: AppTheme.deepBlue,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.favorite_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${ownerProvider.totalFavourites}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Total Favourites Across ${ownerProvider.totalListings} PGs',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.9),
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.softTeal,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: <Widget>[
                          Icon(
                            Icons.privacy_tip_outlined,
                            size: 18,
                            color: AppTheme.teal,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Only aggregate favourite counts are shown to protect seeker privacy.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.deepBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Favourites by PG',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    ...sortedListings.map((PgModel pg) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            onTap: () =>
                                context.push(AppRoutes.pgDetailsPath(pg.id)),
                            leading: const CircleAvatar(
                              backgroundColor: AppTheme.softTeal,
                              child: Icon(
                                Icons.apartment_rounded,
                                color: AppTheme.deepBlue,
                              ),
                            ),
                            title: Text(
                              pg.pgName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${pg.address} • ${pg.isActive ? 'Active' : 'Inactive'}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.softTeal,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    Icons.favorite_rounded,
                                    size: 16,
                                    color: Colors.redAccent,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${pg.favouritesCount}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.deepBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
