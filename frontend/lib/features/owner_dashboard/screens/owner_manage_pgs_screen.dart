import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../pg_listings/models/pg_model.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../providers/owner_pg_provider.dart';
import '../widgets/owner_pg_card.dart';

enum _OwnerListingStatusFilter { all, active, inactive }

class OwnerManagePgsScreen extends StatefulWidget {
  const OwnerManagePgsScreen({super.key});

  @override
  State<OwnerManagePgsScreen> createState() => _OwnerManagePgsScreenState();
}

class _OwnerManagePgsScreenState extends State<OwnerManagePgsScreen> {
  _OwnerListingStatusFilter _statusFilter = _OwnerListingStatusFilter.all;

  Future<void> _confirmDelete(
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

    if (confirmed != true || !mounted) return;

    final bool deleted = await ownerProvider.deletePg(pg.id);
    if (!mounted) return;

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
    OwnerPgProvider ownerProvider,
    PgModel pg,
  ) async {
    final bool ok = await ownerProvider.togglePgActive(pg);
    if (!mounted) return;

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

  @override
  Widget build(BuildContext context) {
    final OwnerPgProvider ownerProvider = context.watch<OwnerPgProvider>();
    final List<PgModel> filtered = ownerProvider.listings.where((PgModel pg) {
      switch (_statusFilter) {
        case _OwnerListingStatusFilter.all:
          return true;
        case _OwnerListingStatusFilter.active:
          return pg.isActive;
        case _OwnerListingStatusFilter.inactive:
          return !pg.isActive;
      }
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My PG Listings'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh Listings',
            onPressed: ownerProvider.isLoading
                ? null
                : () => ownerProvider.loadMyListings(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'manage_pgs_add_fab',
        onPressed: () => context.push(AppRoutes.ownerAddPg),
        backgroundColor: AppTheme.teal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add PG'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double horizontalPad =
                Responsive.horizontalPadding(constraints.maxWidth);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    8,
                    horizontalPad,
                    12,
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        label: Text('All (${ownerProvider.totalListings})'),
                        selected:
                            _statusFilter == _OwnerListingStatusFilter.all,
                        onSelected: (_) => setState(
                          () => _statusFilter = _OwnerListingStatusFilter.all,
                        ),
                      ),
                      ChoiceChip(
                        label:
                            Text('Active (${ownerProvider.activeListings})'),
                        selected:
                            _statusFilter == _OwnerListingStatusFilter.active,
                        onSelected: (_) => setState(
                          () =>
                              _statusFilter = _OwnerListingStatusFilter.active,
                        ),
                      ),
                      ChoiceChip(
                        label: Text(
                          'Inactive (${ownerProvider.inactiveListings})',
                        ),
                        selected: _statusFilter ==
                            _OwnerListingStatusFilter.inactive,
                        onSelected: (_) => setState(
                          () => _statusFilter =
                              _OwnerListingStatusFilter.inactive,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => ownerProvider.loadMyListings(),
                    child: _buildListBody(ownerProvider, filtered),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildListBody(
    OwnerPgProvider ownerProvider,
    List<PgModel> filtered,
  ) {
    if (ownerProvider.isLoading && ownerProvider.listings.isEmpty) {
      return const PgLoadingView(message: 'Loading your PG listings...');
    }

    if (ownerProvider.errorMessage != null && ownerProvider.listings.isEmpty) {
      return PgErrorView(
        message: ownerProvider.errorMessage!,
        onRetry: () => ownerProvider.loadMyListings(),
      );
    }

    if (filtered.isEmpty) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          return ListView(
            children: <Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                  child: PgEmptyView(
                    icon: Icons.apartment_outlined,
                    title: _statusFilter == _OwnerListingStatusFilter.all
                        ? 'No PG listings yet'
                        : 'No matching listings',
                    subtitle: _statusFilter == _OwnerListingStatusFilter.all
                        ? 'Tap "Add PG" to publish your first property.'
                        : 'Try switching status filter to view other listings.',
                    actionLabel: _statusFilter == _OwnerListingStatusFilter.all
                        ? 'Add New PG'
                        : 'Show All',
                    onAction: () {
                      if (_statusFilter == _OwnerListingStatusFilter.all) {
                        context.push(AppRoutes.ownerAddPg);
                      } else {
                        setState(
                          () => _statusFilter = _OwnerListingStatusFilter.all,
                        );
                      }
                    },
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return ResponsiveCardListView(
      itemCount: filtered.length,
      topPadding: 4,
      bottomPadding: 96,
      itemBuilder: (BuildContext context, int index) {
        final PgModel pg = filtered[index];
        return OwnerPgCard(
          pg: pg,
          isDeleting: ownerProvider.deletingPgId == pg.id,
          isTogglingStatus: ownerProvider.togglingStatusPgId == pg.id,
          onViewDetails: () => context.push(AppRoutes.pgDetailsPath(pg.id)),
          onToggleActive: () => _toggleStatus(ownerProvider, pg),
          onEdit: () => context.push(AppRoutes.ownerEditPg, extra: pg),
          onDelete: () => _confirmDelete(ownerProvider, pg),
        );
      },
    );
  }
}
