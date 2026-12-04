import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../pg_listings/models/pg_model.dart';

/// Card displaying an owner's PG listing with active status, View Details,
/// Activate/Deactivate toggle, Edit, and Delete actions.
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
  });

  final PgModel pg;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onViewDetails;
  final VoidCallback? onToggleActive;
  final bool isTogglingStatus;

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (photoUrl != null && photoUrl.isNotEmpty)
                  Image.network(
                    photoUrl,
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
                    errorBuilder: (_, __, ___) => _PlaceholderBanner(),
                  )
                else
                  _PlaceholderBanner(),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Row(
                    children: <Widget>[
                      _StatusBadge(
                        label: pg.isActive ? 'Active' : 'Inactive',
                        backgroundColor: pg.isActive
                            ? AppTheme.teal
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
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
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  pg.pgName,
                  style: textTheme.titleMedium?.copyWith(fontSize: 17),
                  maxLines: 1,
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
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isDeleting ? null : onEdit,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isDeleting ? null : onDelete,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          foregroundColor: AppTheme.errorColor,
                          side: const BorderSide(color: AppTheme.errorColor),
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
                            : const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ),
                if (onViewDetails != null || onToggleActive != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      if (onViewDetails != null)
                        Expanded(
                          child: TextButton.icon(
                            onPressed: onViewDetails,
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            label: const Text('View Details'),
                          ),
                        ),
                      if (onToggleActive != null)
                        Expanded(
                          child: TextButton.icon(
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
                                        ? Icons.pause_circle_outline_rounded
                                        : Icons.play_circle_outline_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              pg.isActive ? 'Deactivate' : 'Activate',
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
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

