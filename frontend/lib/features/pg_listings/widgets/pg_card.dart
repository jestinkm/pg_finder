import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_animations.dart';
import '../models/pg_model.dart';

/// Responsive PG listing card displaying photo, rent, key attributes,
/// animated favourite toggle, and View Details button.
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
    this.heroTag,
  });

  final PgModel pg;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;
  final VoidCallback onViewDetails;
  final bool isCompared;
  final VoidCallback? onToggleCompare;
  final bool compact;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onViewDetails,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isNarrowCard = constraints.maxWidth < 265;
            final double contentPadding = isNarrowCard ? 12 : 14;

            return Column(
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
                  aspectRatio: compact ? 16 / 9 : 16 / 10,
                  heroTag: heroTag,
                ),
                Padding(
                  padding: EdgeInsets.all(contentPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        pg.pgName,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: isNarrowCard ? 15.5 : 16.5,
                        ),
                        maxLines: 2,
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              pg.address,
                              style: textTheme.bodyMedium,
                              maxLines: 2,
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
                            child: AnimatedPressScale(
                              child: OutlinedButton(
                                onPressed: onViewDetails,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(42),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'View Details',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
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
                                foregroundColor: isCompared
                                    ? Colors.white
                                    : AppTheme.deepBlue,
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
            );
          },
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
    required this.aspectRatio,
    this.heroTag,
  });

  final String? photoUrl;
  final String genderLabel;
  final double? distanceKm;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;
  final double aspectRatio;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final String? resolvedPhoto = photoUrl;
    final double maxBannerHeight = aspectRatio > 1.7 ? 138 : 144;
    final Widget imageWidget = (resolvedPhoto != null && resolvedPhoto.isNotEmpty)
        ? Image.network(
            resolvedPhoto,
            fit: BoxFit.cover,
            frameBuilder: (
              BuildContext context,
              Widget child,
              int? frame,
              bool wasSynchronouslyLoaded,
            ) {
              if (wasSynchronouslyLoaded ||
                  MediaQuery.disableAnimationsOf(context)) {
                return child;
              }
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                child: child,
              );
            },
            loadingBuilder: (
              BuildContext context,
              Widget child,
              ImageChunkEvent? loadingProgress,
            ) {
              if (loadingProgress == null) return child;
              return const PgShimmerBox(height: double.infinity, borderRadius: 0);
            },
            errorBuilder: (_, __, ___) => _PlaceholderImage(),
          )
        : _PlaceholderImage();

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxBannerHeight),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (heroTag != null && heroTag!.isNotEmpty)
            Hero(tag: heroTag!, child: imageWidget)
          else
            imageWidget,
          Positioned(
            top: 10,
            left: 10,
            right: 54,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _OverlayBadge(
                  text: genderLabel,
                  backgroundColor: AppTheme.deepBlue.withValues(alpha: 0.88),
                ),
                if (distanceKm != null)
                  _OverlayBadge(
                    text: '${distanceKm!.toStringAsFixed(1)} km',
                    backgroundColor: AppTheme.teal.withValues(alpha: 0.92),
                  ),
              ],
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: AnimatedFavouriteButton(
              isFavourite: isFavourite,
              onPressed: onToggleFavourite,
            ),
          ),
        ],
      ),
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
          size: 46,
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
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.deepBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
