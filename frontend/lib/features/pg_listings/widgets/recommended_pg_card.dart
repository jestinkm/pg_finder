import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_animations.dart';
import '../models/pg_model.dart';
import '../models/recommendation_model.dart';

/// Card rendered inside the Smart Recommendations section showing match score,
/// relevance label, truthful recommendation explanations, facilities, and actions.
class RecommendedPgCard extends StatelessWidget {
  const RecommendedPgCard({
    super.key,
    required this.recommendation,
    required this.isFavourite,
    required this.onToggleFavourite,
    required this.onViewDetails,
    this.isCompared = false,
    this.onToggleCompare,
    this.heroTag,
  });

  final RecommendedPg recommendation;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;
  final VoidCallback onViewDetails;
  final bool isCompared;
  final VoidCallback? onToggleCompare;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final PgModel pg = recommendation.pg;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? photoUrl =
        pg.resolvedPhotos.isNotEmpty ? pg.resolvedPhotos.first : null;
    final List<String> topFacilities = pg.features
        .map((String f) => f.trim())
        .where((String f) => f.isNotEmpty)
        .take(2)
        .toList();

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onViewDetails,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isNarrow = constraints.maxWidth < 265;
            final double pad = isNarrow ? 12 : 14;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (photoUrl != null && photoUrl.isNotEmpty)
                        () {
                          final Widget img = Image.network(
                            photoUrl,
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
                              return const PgShimmerBox(
                                height: double.infinity,
                                borderRadius: 0,
                              );
                            },
                            errorBuilder: (_, __, ___) => _PlaceholderBanner(),
                          );
                          return (heroTag != null && heroTag!.isNotEmpty)
                              ? Hero(tag: heroTag!, child: img)
                              : img;
                        }()
                      else
                        (heroTag != null && heroTag!.isNotEmpty)
                            ? Hero(tag: heroTag!, child: _PlaceholderBanner())
                            : _PlaceholderBanner(),
                      Positioned(
                        top: 10,
                        left: 10,
                        right: 54,
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.deepBlue.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 13,
                                  color: Color(0xFF99F6E4),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '${recommendation.relevanceScore}% • ${recommendation.matchLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: AnimatedFavouriteButton(
                          isFavourite: isFavourite,
                          onPressed: onToggleFavourite,
                          iconSize: 19,
                          padding: const EdgeInsets.all(7),
                        ),
                      ),
                      Positioned(
                        bottom: 10,
                        left: 10,
                        right: 10,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                pg.genderLabel,
                                style: const TextStyle(
                                  color: AppTheme.deepBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (pg.distanceKm != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.teal.withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  '${pg.distanceKm!.toStringAsFixed(1)} km away',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(pad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        pg.pgName,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: isNarrow ? 15 : 16,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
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
                      const SizedBox(height: 5),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.location_on_outlined,
                              size: 15,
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
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _FacilityChip(
                            icon: Icons.meeting_room_outlined,
                            label: pg.roomType,
                          ),
                          _FacilityChip(
                            icon: Icons.restaurant_outlined,
                            label: pg.foodLabel,
                          ),
                          _FacilityChip(
                            icon: Icons.people_outline_rounded,
                            label: pg.sharingLabel,
                          ),
                          for (final String facility in topFacilities)
                            _FacilityChip(
                              icon: Icons.check_circle_outline_rounded,
                              label: facility,
                            ),
                        ],
                      ),
                      if (recommendation.reasons.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.softTeal.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: recommendation.reasons
                                .take(3)
                                .map(
                                  (String reason) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 1.5,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        const Padding(
                                          padding: EdgeInsets.only(top: 1),
                                          child: Icon(
                                            Icons.verified_rounded,
                                            size: 13.5,
                                            color: AppTheme.teal,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            reason,
                                            style: const TextStyle(
                                              color: AppTheme.deepBlue,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: AnimatedPressScale(
                              child: OutlinedButton(
                                onPressed: onViewDetails,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(40),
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
                                minimumSize: const Size(40, 40),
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

class _PlaceholderBanner extends StatelessWidget {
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
          size: 42,
          color: Colors.white.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}

class _FacilityChip extends StatelessWidget {
  const _FacilityChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: AppTheme.teal),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
