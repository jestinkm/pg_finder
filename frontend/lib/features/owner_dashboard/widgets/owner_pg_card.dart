import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_animations.dart';
import '../../pg_listings/models/pg_model.dart';

/// Responsive card displaying an owner's PG listing with active status,
/// View Details, Activate/Deactivate toggle, Edit, and Delete actions.
class OwnerPgCard extends StatelessWidget {
  const OwnerPgCard({
    super.key,
    required this.pg,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
    this.onViewDetails,
    this.onToggleActive,
    this.isTogglingStatus = false,
    this.heroTag,
  });

  final PgModel pg;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onViewDetails;
  final VoidCallback? onToggleActive;
  final bool isTogglingStatus;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? photoUrl =
        pg.resolvedPhotos.isNotEmpty ? pg.resolvedPhotos.first : null;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onViewDetails,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isNarrow = constraints.maxWidth < 280;
            final double pad = isNarrow ? 12 : 14;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 140),
                  child: AspectRatio(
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
                        right: 10,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            _StatusBadge(
                              label: pg.isActive ? 'Active' : 'Inactive',
                              backgroundColor: pg.isActive
                                  ? AppTheme.teal
                                  : const Color(0xFF64748B),
                            ),
                            _StatusBadge(
                              label: pg.genderLabel,
                              backgroundColor:
                                  AppTheme.deepBlue.withValues(alpha: 0.9),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ),
                Padding(
                  padding: EdgeInsets.all(pad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        pg.pgName,
                        style: textTheme.titleMedium?.copyWith(fontSize: 16.5),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pg.rent.formattedRange,
                        style: const TextStyle(
                          color: AppTheme.deepBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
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
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.softTeal,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.favorite_rounded,
                                  size: 14,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${pg.favouritesCount}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.deepBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _ResponsiveButtonPair(
                        stack: isNarrow,
                        first: AnimatedPressScale(
                          enabled: !isDeleting,
                          child: OutlinedButton.icon(
                            onPressed: isDeleting ? null : onEdit,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(42),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text(
                              'Edit',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        second: AnimatedPressScale(
                          enabled: !isDeleting,
                          child: OutlinedButton.icon(
                            onPressed: isDeleting ? null : onDelete,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(42),
                              foregroundColor: AppTheme.errorColor,
                              side:
                                  const BorderSide(color: AppTheme.errorColor),
                            ),
                            icon: isDeleting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.errorColor,
                                    ),
                                  )
                                : const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                  ),
                            label: const Text(
                              'Delete',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      if (onViewDetails != null ||
                          onToggleActive != null) ...<Widget>[
                        const SizedBox(height: 10),
                        _ResponsiveButtonPair(
                          stack: isNarrow,
                          first: onViewDetails != null
                              ? TextButton.icon(
                                  onPressed: onViewDetails,
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'View Details',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : null,
                          second: onToggleActive != null
                              ? TextButton.icon(
                                  onPressed: isTogglingStatus || isDeleting
                                      ? null
                                      : onToggleActive,
                                  icon: isTogglingStatus
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          pg.isActive
                                              ? Icons
                                                  .pause_circle_outline_rounded
                                              : Icons
                                                  .play_circle_outline_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    pg.isActive ? 'Deactivate' : 'Activate',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : null,
                        ),
                      ],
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

class _ResponsiveButtonPair extends StatelessWidget {
  const _ResponsiveButtonPair({
    required this.stack,
    this.first,
    this.second,
  });

  final bool stack;
  final Widget? first;
  final Widget? second;

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = <Widget>[
      if (first != null) first!,
      if (second != null) second!,
    ];
    if (children.isEmpty) return const SizedBox.shrink();
    if (children.length == 1) return children.first;

    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          children[0],
          const SizedBox(height: 8),
          children[1],
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(child: children[0]),
        const SizedBox(width: 12),
        Expanded(child: children[1]),
      ],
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
          size: 46,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.backgroundColor,
  });

  final String label;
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
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
