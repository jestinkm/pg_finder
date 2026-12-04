import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/error_banner.dart';
import '../../auth/models/user_model.dart';
import '../models/pg_model.dart';
import '../models/review_model.dart';
import '../providers/pg_provider.dart';

/// Displays average PG rating, review count, review list, and owner/user-aware
/// Write / Edit / Delete review controls inside [PgDetailsScreen].
class PgReviewsSection extends StatelessWidget {
  const PgReviewsSection({
    super.key,
    required this.pg,
    required this.currentUser,
    required this.pgProvider,
  });

  final PgModel pg;
  final UserModel? currentUser;
  final PgProvider pgProvider;

  bool get _isOwnPg =>
      currentUser != null &&
      currentUser!.id.isNotEmpty &&
      pg.owner.id == currentUser!.id;

  Future<void> _openReviewSheet(
    BuildContext context, {
    ReviewModel? existingReview,
  }) async {
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ReviewEditorSheet(
        pgId: pg.id,
        pgName: pg.pgName,
        existingReview: existingReview,
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingReview == null
                ? 'Review submitted successfully'
                : 'Review updated successfully',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteReview(
    BuildContext context,
    ReviewModel review,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete Review'),
          content: const Text(
            'Are you sure you want to delete your review for this PG?',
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

    if (confirmed != true || !context.mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool deleted = await pgProvider.deleteReview(
      pgId: pg.id,
      reviewId: review.id,
    );
    if (!context.mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? 'Review deleted successfully'
              : (pgProvider.reviewActionError ?? 'Unable to delete review'),
        ),
        backgroundColor: deleted ? null : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ReviewSummary summary = pgProvider.selectedPgReviewSummary;
    final List<ReviewModel> reviews = pgProvider.selectedPgReviews;
    final ReviewModel? myReview = pgProvider.userReviewFor(currentUser?.id);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Ratings & Reviews',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary.totalReviews == 0
                          ? 'No reviews submitted yet'
                          : 'Verified resident and seeker feedback',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                if (currentUser != null && !_isOwnPg)
                  AnimatedPressScale(
                    child: FilledButton.icon(
                      onPressed: () => _openReviewSheet(
                        context,
                        existingReview: myReview,
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      icon: Icon(
                        myReview == null
                            ? Icons.rate_review_outlined
                            : Icons.edit_outlined,
                        size: 18,
                      ),
                      label: Text(
                        myReview == null ? 'Write Review' : 'Edit My Review',
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _RatingSummaryBanner(summary: summary),
            if (_isOwnPg) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppTheme.deepBlue,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'You own this PG listing, so you can view resident reviews here without submitting a review.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (pgProvider.isLoadingReviews && reviews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CircularProgressIndicator(color: AppTheme.teal),
                      SizedBox(height: 10),
                      Text('Loading reviews...'),
                    ],
                  ),
                ),
              )
            else if (pgProvider.reviewsError != null && reviews.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppTheme.errorColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            pgProvider.reviewsError!,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: () => pgProvider.loadReviewsForPg(pg.id),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (reviews.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Column(
                  children: <Widget>[
                    const Icon(
                      Icons.star_outline_rounded,
                      size: 32,
                      color: AppTheme.teal,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No reviews yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isOwnPg
                          ? 'Reviews shared by tenants and seekers will appear here.'
                          : 'Be the first to share your rating and experience.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              Column(
                children: <Widget>[
                  if (pgProvider.reviewsError != null) ...<Widget>[
                    ErrorBanner(message: pgProvider.reviewsError!),
                    const SizedBox(height: 12),
                  ],
                  for (int index = 0; index < reviews.length; index++) ...<Widget>[
                    _ReviewCard(
                      review: reviews[index],
                      isAuthor: currentUser != null &&
                          currentUser!.id == reviews[index].user.id,
                      isDeleting:
                          pgProvider.deletingReviewId == reviews[index].id,
                      onEdit: () => _openReviewSheet(
                        context,
                        existingReview: reviews[index],
                      ),
                      onDelete: () =>
                          _confirmDeleteReview(context, reviews[index]),
                    ),
                    if (index < reviews.length - 1) const SizedBox(height: 12),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _RatingSummaryBanner extends StatelessWidget {
  const _RatingSummaryBanner({required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final String scoreText = summary.totalReviews > 0
        ? summary.averageRating.toStringAsFixed(1)
        : '0.0';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softTeal.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.teal.withValues(alpha: 0.28)),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.deepBlue,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.star_rounded,
                  color: Color(0xFFFBBF24),
                  size: 22,
                ),
                const SizedBox(width: 6),
                Text(
                  scoreText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Text(
                  ' / 5',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _StarDisplayRow(
                rating: summary.averageRating,
                size: 18,
              ),
              const SizedBox(height: 4),
              Text(
                summary.totalReviews == 1
                    ? 'Based on 1 review'
                    : 'Based on ${summary.totalReviews} reviews',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTheme.deepBlue,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.isAuthor,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
  });

  final ReviewModel review;
  final bool isAuthor;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final DateTime local = dt.toLocal();
    final String day = local.day.toString().padLeft(2, '0');
    final String month = _months[local.month - 1];
    return '$day $month ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final String authorName = review.user.name.trim().isNotEmpty
        ? review.user.name.trim()
        : 'PG Finder User';
    final String initial = authorName[0].toUpperCase();
    final String dateText = _formatDate(review.createdAt);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAuthor
              ? AppTheme.teal.withValues(alpha: 0.45)
              : AppTheme.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.softTeal,
                child: review.user.profilePicture != null &&
                        review.user.profilePicture!.isNotEmpty
                    ? ClipOval(
                        child: Image.network(
                          review.user.profilePicture!,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Text(
                            initial,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.deepBlue,
                            ),
                          ),
                        ),
                      )
                    : Text(
                        initial,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.deepBlue,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          authorName,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontSize: 15,
                                  ),
                        ),
                        if (isAuthor)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.softTeal,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'You',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.teal,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _StarDisplayRow(
                          rating: review.rating.toDouble(),
                          size: 15,
                        ),
                        if (dateText.isNotEmpty)
                          Text(
                            review.isEdited ? '$dateText (Edited)' : dateText,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isAuthor)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Edit review',
                      onPressed: isDeleting ? null : onEdit,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: AppTheme.deepBlue,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete review',
                      onPressed: isDeleting ? null : onDelete,
                      visualDensity: VisualDensity.compact,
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
                              size: 19,
                              color: AppTheme.errorColor,
                            ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            review.comment,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textPrimary,
                ),
          ),
        ],
      ),
    );
  }
}

class _StarDisplayRow extends StatelessWidget {
  const _StarDisplayRow({
    required this.rating,
    this.size = 16,
  });

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(5, (int index) {
        final double starThreshold = index + 1;
        IconData icon;
        if (rating >= starThreshold) {
          icon = Icons.star_rounded;
        } else if (rating >= starThreshold - 0.5) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_outline_rounded;
        }
        return Icon(
          icon,
          size: size,
          color: const Color(0xFFF59E0B),
        );
      }),
    );
  }
}

class _ReviewEditorSheet extends StatefulWidget {
  const _ReviewEditorSheet({
    required this.pgId,
    required this.pgName,
    this.existingReview,
  });

  final String pgId;
  final String pgName;
  final ReviewModel? existingReview;

  @override
  State<_ReviewEditorSheet> createState() => _ReviewEditorSheetState();
}

class _ReviewEditorSheetState extends State<_ReviewEditorSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _commentController;
  late int _rating;
  String? _localError;

  static const Map<int, String> _ratingLabels = <int, String>{
    1: 'Poor',
    2: 'Fair',
    3: 'Good',
    4: 'Very Good',
    5: 'Excellent',
  };

  @override
  void initState() {
    super.initState();
    _rating = widget.existingReview?.rating ?? 5;
    _commentController = TextEditingController(
      text: widget.existingReview?.comment ?? '',
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final PgProvider pgProvider = context.read<PgProvider>();
    if (pgProvider.isSubmittingReview) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _localError = null);

    final bool ok = widget.existingReview == null
        ? await pgProvider.addReview(
            pgId: widget.pgId,
            rating: _rating,
            comment: _commentController.text,
          )
        : await pgProvider.updateReview(
            pgId: widget.pgId,
            reviewId: widget.existingReview!.id,
            rating: _rating,
            comment: _commentController.text,
          );

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _localError = pgProvider.reviewActionError ??
            'Could not save review. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final PgProvider pgProvider = context.watch<PgProvider>();
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    final bool isEditing = widget.existingReview != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + viewInsets.bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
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
              Text(
                isEditing ? 'Edit Review' : 'Write a Review',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                widget.pgName,
                style: Theme.of(context).textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (_localError != null) ...<Widget>[
                const SizedBox(height: 12),
                ErrorBanner(message: _localError!),
              ],
              const SizedBox(height: 16),
              Text(
                'Your Rating',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  ...List<Widget>.generate(5, (int index) {
                    final int value = index + 1;
                    final bool selected = value <= _rating;
                    return IconButton(
                      tooltip: '$value star${value > 1 ? 's' : ''}',
                      onPressed: pgProvider.isSubmittingReview
                          ? null
                          : () => setState(() => _rating = value),
                      icon: AnimatedScale(
                        scale: value == _rating ? 1.15 : 1.0,
                        duration: const Duration(milliseconds: 140),
                        child: Icon(
                          selected
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 32,
                          color: selected
                              ? const Color(0xFFF59E0B)
                              : AppTheme.textSecondary,
                        ),
                      ),
                    );
                  }),
                  const SizedBox(width: 6),
                  Chip(
                    label: Text(
                      '$_rating/5 • ${_ratingLabels[_rating] ?? ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.deepBlue,
                      ),
                    ),
                    backgroundColor: AppTheme.softTeal,
                    side: BorderSide.none,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _commentController,
                enabled: !pgProvider.isSubmittingReview,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(
                  labelText: 'Your Review',
                  hintText:
                      'Share details about cleanliness, food, safety, and owner responsiveness...',
                  alignLabelWithHint: true,
                ),
                validator: (String? value) {
                  final String trimmed = value?.trim() ?? '';
                  if (trimmed.length < 3) {
                    return 'Please write at least 3 characters.';
                  }
                  if (trimmed.length > 1000) {
                    return 'Review comment cannot exceed 1000 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: pgProvider.isSubmittingReview ? null : _submit,
                child: pgProvider.isSubmittingReview
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          color: Colors.white,
                        ),
                      )
                    : Text(isEditing ? 'Update Review' : 'Submit Review'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
