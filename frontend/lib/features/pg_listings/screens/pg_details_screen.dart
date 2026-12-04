import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../pg_map/providers/pg_map_provider.dart';
import '../models/pg_model.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import '../widgets/pg_state_views.dart';

class PgDetailsScreen extends StatefulWidget {
  const PgDetailsScreen({
    super.key,
    required this.pgId,
  });

  final String pgId;

  @override
  State<PgDetailsScreen> createState() => _PgDetailsScreenState();
}

class _PgDetailsScreenState extends State<PgDetailsScreen> {
  int _currentPhotoIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PgProvider>().loadPgDetails(widget.pgId);
    });
  }

  @override
  void didUpdateWidget(covariant PgDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pgId != widget.pgId) {
      setState(() => _currentPhotoIndex = 0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<PgProvider>().loadPgDetails(widget.pgId);
      });
    }
  }

  bool _isOwnerViewing(BuildContext context) {
    try {
      return context.read<AuthProvider>().user?.role == UserRole.owner;
    } catch (_) {
      return false;
    }
  }

  void _navigateBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go(_isOwnerViewing(context) ? AppRoutes.ownerHome : AppRoutes.userHome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PgProvider pgProvider = context.watch<PgProvider>();
    final FavouriteProvider favProvider = context.watch<FavouriteProvider>();
    final PgModel? pg = pgProvider.selectedPg;
    final bool isOwner = _isOwnerViewing(context);
    final bool hasAvailablePg = pg != null && (pg.isActive || isOwner);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Listings',
          onPressed: _navigateBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('PG Details'),
        actions: <Widget>[
          if (hasAvailablePg) ...<Widget>[
            IconButton(
              tooltip: pgProvider.isSelectedForCompare(pg.id)
                  ? 'Remove from compare'
                  : 'Add to compare',
              onPressed: () {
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
              icon: Icon(
                Icons.compare_arrows_rounded,
                color: pgProvider.isSelectedForCompare(pg.id)
                    ? AppTheme.teal
                    : AppTheme.deepBlue,
              ),
            ),
            IconButton(
              tooltip: 'Toggle Favourite',
              onPressed: () => favProvider.toggleFavourite(pg),
              icon: Icon(
                favProvider.isFavourite(pg.id)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: favProvider.isFavourite(pg.id)
                    ? Colors.redAccent
                    : AppTheme.deepBlue,
              ),
            ),
          ],
        ],
      ),
      body: _buildBody(pgProvider, pg),
    );
  }

  Widget _buildBody(PgProvider pgProvider, PgModel? pg) {
    if (pgProvider.isLoadingDetails) {
      return const PgLoadingView(message: 'Loading PG details...');
    }

    if (pgProvider.detailsError != null) {
      final String errorLower = pgProvider.detailsError!.toLowerCase();
      final bool isUnavailable = errorLower.contains('not found') ||
          errorLower.contains('unavailable') ||
          errorLower.contains('invalid pg');

      if (isUnavailable) {
        return PgEmptyView(
          icon: Icons.home_work_outlined,
          title: 'PG listing unavailable',
          subtitle:
              'This PG listing may have been deleted or is no longer available.',
          actionLabel: 'Go Back',
          onAction: () => Navigator.of(context).maybePop(),
        );
      }

      return PgErrorView(
        message: pgProvider.detailsError!,
        onRetry: () => pgProvider.loadPgDetails(widget.pgId),
      );
    }

    if (pg == null || (!pg.isActive && !_isOwnerViewing(context))) {
      return PgEmptyView(
        icon: Icons.home_work_outlined,
        title: 'PG listing unavailable',
        subtitle:
            'This PG listing may have been removed or is no longer available.',
        actionLabel: 'Go Back',
        onAction: () => Navigator.of(context).maybePop(),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height: 220,
                  child: pg.resolvedPhotos.isNotEmpty
                      ? Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            PageView.builder(
                              itemCount: pg.resolvedPhotos.length,
                              onPageChanged: (int index) {
                                setState(() => _currentPhotoIndex = index);
                              },
                              itemBuilder: (_, int index) => Image.network(
                                pg.resolvedPhotos[index],
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _FallbackHero(),
                              ),
                            ),
                            if (pg.resolvedPhotos.length > 1)
                              Positioned(
                                right: 12,
                                bottom: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.62),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${_currentPhotoIndex + 1} / ${pg.resolvedPhotos.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
                      : _FallbackHero(),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      pg.pgName,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.deepBlue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      pg.rent.formattedRange,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: AppTheme.teal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      pg.address,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _DetailChip(label: pg.genderLabel),
                  _DetailChip(label: pg.roomType),
                  _DetailChip(label: pg.foodLabel),
                  _DetailChip(label: pg.sharingLabel),
                ],
              ),
              if (pg.features.isNotEmpty) ...<Widget>[
                const SizedBox(height: 22),
                Text(
                  'Amenities & Features',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: pg.features
                      .map(
                        (String feature) => Chip(
                          avatar: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: AppTheme.teal,
                          ),
                          label: Text(feature),
                          backgroundColor: Colors.white,
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 22),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Contact & Owner Information',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      if (pg.owner.name != null)
                        _ContactRow(
                          icon: Icons.person_outline_rounded,
                          text: pg.owner.name!,
                        ),
                      _ContactRow(
                        icon: Icons.phone_outlined,
                        text: pg.contact,
                      ),
                      if (pg.email != null && pg.email!.isNotEmpty)
                        _ContactRow(
                          icon: Icons.email_outlined,
                          text: pg.email!,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Location & Map',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      _ContactRow(
                        icon: Icons.location_on_outlined,
                        text: pg.address,
                      ),
                      if (pg.location?.hasCoordinates == true)
                        _ContactRow(
                          icon: Icons.my_location_rounded,
                          text:
                              'Lat: ${pg.location!.latitude!.toStringAsFixed(5)}, Lng: ${pg.location!.longitude!.toStringAsFixed(5)}',
                        )
                      else
                        _ContactRow(
                          icon: Icons.location_off_outlined,
                          text:
                              'Location coordinates are unavailable for directions.',
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => context.push(AppRoutes.pgMap),
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text('Nearby Map'),
                            ),
                          ),
                          if (pg.location?.hasCoordinates == true) ...<Widget>[
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () async {
                                  final ScaffoldMessengerState messenger =
                                      ScaffoldMessenger.of(context);
                                  final bool ok = await context
                                      .read<PgMapProvider>()
                                      .openDirections(pg);
                                  if (!ok && mounted) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Unable to open Google Maps directions.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.directions_rounded,
                                  size: 18,
                                ),
                                label: const Text('Directions'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackHero extends StatelessWidget {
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
          size: 72,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppTheme.deepBlue,
        ),
      ),
      backgroundColor: AppTheme.softTeal,
      side: BorderSide.none,
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: AppTheme.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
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

