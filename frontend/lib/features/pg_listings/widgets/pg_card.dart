import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/pg_model.dart';

/// Reusable PG listing card displaying photo, rent, key attributes,
/// favourite toggle, and View Details button.
class PgCard extends StatelessWidget {
  const PgCard({
    super.key,
    required this.pg,
    required this.isFavourite,
    required this.onToggleFavourite,
    required this.onViewDetails,
    this.isCompared = false,
    this.onToggleCompare,
    this.compact = false,
  });

  final PgModel pg;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;
  final VoidCallback onViewDetails;
  final bool isCompared;
  final VoidCallback? onToggleCompare;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onViewDetails,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _PgImageBanner(
              photoUrl: pg.resolvedPhotos.isNotEmpty
                  ? pg.resolvedPhotos.first
                  : null,
              genderLabel: pg.genderLabel,
              distanceKm: pg.distanceKm,
              isFavourite: isFavourite,
              onToggleFavourite: onToggleFavourite,
              height: compact ? 136 : 168,
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    pg.pgName,
                    style: textTheme.titleMedium?.copyWith(
                      fontSize: 16.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pg.rent.formattedRange,
                    style: const TextStyle(
                      color: AppTheme.deepBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          pg.address,
                          style: textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      _AttributeChip(
                        icon: Icons.meeting_room_outlined,
                        label: pg.roomType,
                      ),
                      _AttributeChip(
                        icon: Icons.restaurant_outlined,
                        label: pg.foodLabel,
                      ),
                      _AttributeChip(
                        icon: Icons.people_outline_rounded,
                        label: pg.sharingLabel,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onViewDetails,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(42),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('View Details'),
                        ),
                      ),
                      if (onToggleCompare != null) ...<Widget>[
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: isCompared
                              ? 'Remove from compare'
                              : 'Add to compare',
                          onPressed: onToggleCompare,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(42, 42),
                            backgroundColor: isCompared
                                ? AppTheme.deepBlue
                                : AppTheme.softTeal,
                            foregroundColor:
                                isCompared ? Colors.white : AppTheme.deepBlue,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: Icon(
                            isCompared
                                ? Icons.compare_arrows_rounded
                                : Icons.compare_arrows_outlined,
                            size: 20,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PgImageBanner extends StatelessWidget {
  const _PgImageBanner({
    required this.photoUrl,
    required this.genderLabel,
    required this.distanceKm,
    required this.isFavourite,
    required this.onToggleFavourite,
    required this.height,
  });

  final String? photoUrl;
  final String genderLabel;
  final double? distanceKm;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;
  final double height;

  @override
  Widget build(BuildContext context) {
    final String? resolvedPhoto = photoUrl;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (resolvedPhoto != null && resolvedPhoto.isNotEmpty)
            Image.network(
              resolvedPhoto,
              fit: BoxFit.cover,
              loadingBuilder: (
                BuildContext context,
                Widget child,
                ImageChunkEvent? loadingProgress,
              ) {
                if (loadingProgress == null) return child;
                return const DecoratedBox(
                  decoration: BoxDecoration(color: AppTheme.softTeal),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.teal,
                      ),
                    ),
                  ),
                );
              },
              errorBuilder: (_, __, ___) => _PlaceholderImage(),
            )
          else
            _PlaceholderImage(),
          Positioned(
            top: 10,
            left: 10,
            child: Row(
              children: <Widget>[
                _OverlayBadge(
                  text: genderLabel,
                  backgroundColor: AppTheme.deepBlue.withValues(alpha: 0.88),
                ),
                if (distanceKm != null) ...<Widget>[
                  const SizedBox(width: 6),
                  _OverlayBadge(
                    text: '${distanceKm!.toStringAsFixed(1)} km',
                    backgroundColor: AppTheme.teal.withValues(alpha: 0.92),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: Material(
              color: Colors.white.withValues(alpha: 0.92),
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: onToggleFavourite,
                tooltip:
                    isFavourite ? 'Remove from favourites' : 'Add to favourites',
                icon: Icon(
                  isFavourite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFavourite ? Colors.redAccent : AppTheme.deepBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceholderImage extends StatelessWidget {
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
      child: Center(
        child: Icon(
          Icons.apartment_rounded,
          size: 48,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _OverlayBadge extends StatelessWidget {
  const _OverlayBadge({
    required this.text,
    required this.backgroundColor,
  });

  final String text;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AttributeChip extends StatelessWidget {
  const _AttributeChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.softTeal,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: AppTheme.teal),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.deepBlue,
            ),
          ),
        ],
      ),
    );
  }
}
