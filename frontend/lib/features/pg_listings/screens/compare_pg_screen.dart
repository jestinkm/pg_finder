import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../models/pg_model.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import '../widgets/pg_state_views.dart';

class ComparePgScreen extends StatefulWidget {
  const ComparePgScreen({super.key});

  @override
  State<ComparePgScreen> createState() => _ComparePgScreenState();
}

class _ComparePgScreenState extends State<ComparePgScreen> {
  bool _isRefreshing = false;

  Future<void> _refreshSelected(PgProvider pgProvider) async {
    if (_isRefreshing || pgProvider.comparePgs.isEmpty) return;
    setState(() => _isRefreshing = true);

    final List<String> removedNames =
        await pgProvider.refreshCompareListings();
    if (!mounted) return;
    setState(() => _isRefreshing = false);

    if (removedNames.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Removed unavailable listing(s): ${removedNames.join(', ')}',
          ),
        ),
      );
    }
  }

  Future<void> _openAddPgPicker(
    BuildContext context,
    PgProvider pgProvider,
    FavouriteProvider favProvider,
  ) async {
    final Map<String, PgModel> poolMap = <String, PgModel>{};
    for (final PgModel pg in <PgModel>[
      ...pgProvider.availableCompareCandidates,
      ...favProvider.favouritePgs,
    ]) {
      if (pg.isActive) {
        poolMap[pg.id] = pg;
      }
    }
    final List<PgModel> candidates = poolMap.values.toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        final double maxHeight = MediaQuery.of(sheetContext).size.height * 0.72;
        return Consumer<PgProvider>(
          builder: (BuildContext ctx, PgProvider liveProvider, _) {
            final bool isFull = liveProvider.isCompareFull;
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.borderColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Select PGs to Compare',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          '${liveProvider.comparePgs.length}/${PgProvider.maxComparePgs}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.teal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Choose 2 to ${PgProvider.maxComparePgs} listings. Duplicate selections are prevented.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    Flexible(
                      child: candidates.isEmpty
                          ? const PgEmptyView(
                              icon: Icons.apartment_outlined,
                              title: 'No PG listings available',
                              subtitle:
                                  'Browse PG listings first to compare them side by side.',
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: candidates.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, int index) {
                                final PgModel pg = candidates[index];
                                final bool selected =
                                    liveProvider.isSelectedForCompare(pg.id);

                                return Card(
                                  margin: EdgeInsets.zero,
                                  child: ListTile(
                                    title: Text(
                                      pg.pgName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '${pg.rent.formattedRange} • ${pg.genderLabel} • ${pg.roomType}',
                                    ),
                                    trailing: selected
                                        ? const Chip(
                                            label: Text('Added'),
                                            backgroundColor: AppTheme.softTeal,
                                            side: BorderSide.none,
                                          )
                                        : FilledButton(
                                            onPressed: isFull
                                                ? null
                                                : () {
                                                    final bool added =
                                                        liveProvider
                                                            .addToCompare(pg);
                                                    if (!added && ctx.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        const SnackBar(
                                                          content: Text(
                                                            'Cannot add PG to comparison.',
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
                                            style: FilledButton.styleFrom(
                                              minimumSize: const Size(76, 36),
                                            ),
                                            child: Text(
                                              isFull ? 'Max 4' : 'Add',
                                            ),
                                          ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatOwnerContact(PgModel pg) {
    final List<String> parts = <String>[
      if (pg.owner.name != null && pg.owner.name!.trim().isNotEmpty)
        pg.owner.name!.trim(),
      if (pg.contact.trim().isNotEmpty) pg.contact.trim(),
      if (pg.email != null && pg.email!.trim().isNotEmpty) pg.email!.trim(),
    ];
    return parts.isEmpty ? 'Not specified' : parts.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final PgProvider pgProvider = context.watch<PgProvider>();
    final FavouriteProvider favProvider = context.watch<FavouriteProvider>();
    final List<PgModel> selectedPgs = pgProvider.comparePgs;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          selectedPgs.isEmpty
              ? 'Compare PGs'
              : 'Compare PGs (${selectedPgs.length}/${PgProvider.maxComparePgs})',
        ),
        actions: <Widget>[
          if (selectedPgs.isNotEmpty)
            IconButton(
              tooltip: 'Verify listings',
              onPressed:
                  _isRefreshing ? null : () => _refreshSelected(pgProvider),
              icon: _isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
          TextButton.icon(
            onPressed: () =>
                _openAddPgPicker(context, pgProvider, favProvider),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add PG'),
          ),
          if (selectedPgs.isNotEmpty)
            IconButton(
              tooltip: 'Clear all',
              onPressed: pgProvider.clearCompare,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (selectedPgs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: selectedPgs.map((PgModel pg) {
                    return InputChip(
                      label: Text(pg.pgName),
                      backgroundColor: AppTheme.softTeal,
                      onDeleted: () => pgProvider.removeFromCompare(pg.id),
                    );
                  }).toList(),
                ),
              ),
            Expanded(
              child: selectedPgs.length < 2
                  ? PgEmptyView(
                      icon: Icons.compare_arrows_rounded,
                      title: selectedPgs.isEmpty
                          ? 'No PGs selected for comparison'
                          : 'Select one more PG to compare',
                      subtitle:
                          'Pick at least two PGs to compare rent, location, gender, room type, sharing, food, and facilities.',
                      actionLabel: 'Select PGs',
                      onAction: () =>
                          _openAddPgPicker(context, pgProvider, favProvider),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(
                              AppTheme.softTeal,
                            ),
                            columnSpacing: 24,
                            dataRowMinHeight: 54,
                            dataRowMaxHeight: 108,
                            headingRowHeight: 112,
                            columns: <DataColumn>[
                              const DataColumn(
                                label: Text(
                                  'Attribute',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.deepBlue,
                                  ),
                                ),
                              ),
                              ...selectedPgs.map((PgModel pg) {
                                final String? thumbUrl =
                                    pg.resolvedPhotos.isNotEmpty
                                        ? pg.resolvedPhotos.first
                                        : null;
                                return DataColumn(
                                  label: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 112,
                                          height: 54,
                                          child: thumbUrl != null &&
                                                  thumbUrl.isNotEmpty
                                              ? Image.network(
                                                  thumbUrl,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      _ThumbFallback(),
                                                )
                                              : _ThumbFallback(),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 130,
                                            ),
                                            child: Text(
                                              pg.pgName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.deepBlue,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Remove ${pg.pgName}',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 16,
                                              color: AppTheme.errorColor,
                                            ),
                                            onPressed: () => pgProvider
                                                .removeFromCompare(pg.id),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                            rows: <DataRow>[
                              _buildRow(
                                'Rent',
                                selectedPgs
                                    .map((PgModel pg) => pg.rent.formattedRange)
                                    .toList(),
                              ),
                              _buildRow(
                                'Min Rent',
                                selectedPgs
                                    .map((PgModel pg) => '₹${pg.rent.minimum}/mo')
                                    .toList(),
                              ),
                              _buildRow(
                                'Max Rent',
                                selectedPgs
                                    .map((PgModel pg) => '₹${pg.rent.maximum}/mo')
                                    .toList(),
                              ),
                              _buildRow(
                                'Location',
                                selectedPgs
                                    .map((PgModel pg) => pg.address)
                                    .toList(),
                              ),
                              _buildRow(
                                'Gender',
                                selectedPgs
                                    .map((PgModel pg) => pg.genderLabel)
                                    .toList(),
                              ),
                              _buildRow(
                                'Room Type',
                                selectedPgs
                                    .map((PgModel pg) => pg.roomType)
                                    .toList(),
                              ),
                              _buildRow(
                                'AC Availability',
                                selectedPgs
                                    .map(
                                      (PgModel pg) =>
                                          pg.roomType.toLowerCase() == 'ac'
                                              ? 'AC Available'
                                              : 'Non-AC',
                                    )
                                    .toList(),
                              ),
                              _buildRow(
                                'Sharing',
                                selectedPgs
                                    .map((PgModel pg) => pg.sharingLabel)
                                    .toList(),
                              ),
                              _buildRow(
                                'Food',
                                selectedPgs
                                    .map((PgModel pg) => pg.foodLabel)
                                    .toList(),
                              ),
                              _buildRow(
                                'Facilities',
                                selectedPgs
                                    .map(
                                      (PgModel pg) => pg.features.isEmpty
                                          ? 'Not specified'
                                          : pg.features.join(', '),
                                    )
                                    .toList(),
                              ),
                              _buildRow(
                                'Owner Contact',
                                selectedPgs.map(_formatOwnerContact).toList(),
                              ),
                              _buildRow(
                                'Distance',
                                selectedPgs
                                    .map(
                                      (PgModel pg) => pg.distanceKm != null
                                          ? '${pg.distanceKm!.toStringAsFixed(1)} km'
                                          : 'N/A',
                                    )
                                    .toList(),
                              ),
                              DataRow(
                                cells: <DataCell>[
                                  const DataCell(
                                    Text(
                                      'Details',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  ...selectedPgs.map((PgModel pg) {
                                    return DataCell(
                                      TextButton(
                                        onPressed: () => context.push(
                                          AppRoutes.pgDetailsPath(pg.id),
                                        ),
                                        child: const Text('View Details'),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  DataRow _buildRow(String label, List<String> values) {
    return DataRow(
      cells: <DataCell>[
        DataCell(
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppTheme.deepBlue,
            ),
          ),
        ),
        ...values.map((String value) {
          return DataCell(
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(value),
            ),
          );
        }),
      ],
    );
  }
}

class _ThumbFallback extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppTheme.deepBlue,
            AppTheme.navyAccent,
            AppTheme.teal,
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.apartment_rounded,
          size: 24,
          color: Colors.white,
        ),
      ),
    );
  }
}

