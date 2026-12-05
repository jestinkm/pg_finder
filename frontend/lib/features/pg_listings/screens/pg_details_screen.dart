import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../bookings/widgets/booking_widgets.dart';
import '../../chat/models/chat_model.dart';
import '../../chat/providers/chat_provider.dart';
import '../../pg_map/providers/pg_map_provider.dart';
import '../models/pg_model.dart';
import '../models/review_model.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import '../widgets/pg_reviews_section.dart';
import '../widgets/pg_state_views.dart';

class PgDetailsScreen extends StatefulWidget {
  const PgDetailsScreen({
    super.key,
    required this.pgId,
    this.heroTag,
  });

  final String pgId;
  final String? heroTag;

  @override
  State<PgDetailsScreen> createState() => _PgDetailsScreenState();
}

class _PgDetailsScreenState extends State<PgDetailsScreen> {
  int _currentPhotoIndex = 0;
  bool _featuresExpanded = true;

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

  UserModel? _currentUser(BuildContext context) {
    try {
      return context.watch<AuthProvider>().user;
    } catch (_) {
      return null;
    }
  }

  BookingProvider? _bookingProvider(BuildContext context) {
    try {
      return context.watch<BookingProvider>();
    } catch (_) {
      return null;
    }
  }

  ChatProvider? _chatProvider(BuildContext context) {
    try {
      return context.watch<ChatProvider>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _openChatWithOwner(BuildContext context, PgModel pg) async {
    ChatProvider? chatProvider;
    try {
      chatProvider = context.read<ChatProvider>();
    } catch (_) {
      return;
    }

    if (pg.id.trim().isEmpty) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final ConversationModel? conv =
        await chatProvider.startOrOpenConversationForPg(pg.id);
    if (!context.mounted) return;

    if (conv != null && conv.id.isNotEmpty) {
      context.push(AppRoutes.chatThreadPath(conv.id), extra: conv);
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            chatProvider.actionError ?? 'Unable to open chat right now.',
          ),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  Future<void> _openBookingSheet(BuildContext context, PgModel pg) async {
    final bool? submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BookingEnquirySheet(
        pgId: pg.id,
        pgName: pg.pgName,
      ),
    );

    if (submitted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Booking enquiry sent to the PG owner!'),
          action: SnackBarAction(
            label: 'View',
            textColor: Colors.white,
            onPressed: () => context.push(AppRoutes.myBookings),
          ),
        ),
      );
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
        leading: BackButton(onPressed: _navigateBack),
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
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (Widget child, Animation<double> anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  favProvider.isFavourite(pg.id)
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey<bool>(favProvider.isFavourite(pg.id)),
                  color: favProvider.isFavourite(pg.id)
                      ? Colors.redAccent
                      : AppTheme.deepBlue,
                ),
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

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double horizontalPad = Responsive.horizontalPadding(width);
        final bool isLandscape = Responsive.isLandscape(context);
        final bool isCompact = Responsive.isCompact(width);
        final double contentMaxWidth = width >= 900 ? 780 : 660;
        final double heroHeight = Responsive.detailsHeroHeight(
          width.clamp(0.0, contentMaxWidth),
          isLandscape: isLandscape,
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: contentMaxWidth),
              child: FadeSlideEntrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: SizedBox(
                        height: heroHeight,
                        child: () {
                          final Widget gallery = pg.resolvedPhotos.isNotEmpty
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
                                        errorBuilder: (_, __, ___) =>
                                            _FallbackHero(),
                                      ),
                                    ),
                                    if (pg.resolvedPhotos.length > 1) ...<Widget>[
                                      Positioned(
                                        left: 12,
                                        bottom: 14,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: List<Widget>.generate(
                                            pg.resolvedPhotos.length,
                                            (int idx) {
                                              final bool active = idx == _currentPhotoIndex;
                                              return AnimatedContainer(
                                                duration: MediaQuery.disableAnimationsOf(context)
                                                    ? Duration.zero
                                                    : const Duration(milliseconds: 220),
                                                curve: Curves.easeOutCubic,
                                                width: active ? 18 : 6,
                                                height: 6,
                                                margin: const EdgeInsets.only(right: 5),
                                                decoration: BoxDecoration(
                                                  color: active
                                                      ? Colors.white
                                                      : Colors.white.withValues(alpha: 0.55),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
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
                                          child: AnimatedSwitcher(
                                            duration: MediaQuery.disableAnimationsOf(context)
                                                ? Duration.zero
                                                : const Duration(milliseconds: 180),
                                            child: Text(
                                              '${_currentPhotoIndex + 1} / ${pg.resolvedPhotos.length}',
                                              key: ValueKey<int>(_currentPhotoIndex),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                )
                              : _FallbackHero();
                          final String? tag = widget.heroTag;
                          if (tag != null && tag.isNotEmpty) {
                            return Hero(
                              tag: tag,
                              flightShuttleBuilder: (
                                BuildContext flightContext,
                                Animation<double> animation,
                                HeroFlightDirection flightDirection,
                                BuildContext fromHeroContext,
                                BuildContext toHeroContext,
                              ) {
                                final String? activePhoto =
                                    pg.resolvedPhotos.isNotEmpty
                                        ? pg.resolvedPhotos[_currentPhotoIndex
                                            .clamp(0, pg.resolvedPhotos.length - 1)]
                                        : null;
                                return Material(
                                  type: MaterialType.transparency,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(22),
                                    child: activePhoto != null
                                        ? Image.network(
                                            activePhoto,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _FallbackHero(),
                                          )
                                        : _FallbackHero(),
                                  ),
                                );
                              },
                              child: gallery,
                            );
                          }
                          return gallery;
                        }(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isCompact
                                ? width - horizontalPad * 2
                                : (contentMaxWidth * 0.64),
                          ),
                          child: Text(
                            pg.pgName,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontSize: isCompact ? 23 : 27),
                          ),
                        ),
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
                    const SizedBox(height: 12),
                    _RatingBadgeRow(summary: pgProvider.selectedPgReviewSummary),
                    const SizedBox(height: 14),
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
                      InkWell(
                        onTap: () => setState(
                          () => _featuresExpanded = !_featuresExpanded,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  'Amenities & Features',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              AnimatedRotation(
                                turns: _featuresExpanded ? 0.5 : 0.0,
                                duration: MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: const Icon(
                                  Icons.expand_more_rounded,
                                  color: AppTheme.deepBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedCrossFade(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        sizeCurve: Curves.easeOutCubic,
                        crossFadeState: _featuresExpanded
                            ? CrossFadeState.showFirst
                            : CrossFadeState.showSecond,
                        firstChild: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Wrap(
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
                        ),
                        secondChild: const SizedBox.shrink(),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(isCompact ? 14 : 18),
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
                        padding: EdgeInsets.all(isCompact ? 14 : 18),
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
                              const _ContactRow(
                                icon: Icons.location_off_outlined,
                                text:
                                    'Location coordinates are unavailable for directions.',
                              ),
                            const SizedBox(height: 10),
                            LayoutBuilder(
                              builder: (
                                BuildContext ctx,
                                BoxConstraints btnBox,
                              ) {
                                final bool stackButtons = btnBox.maxWidth < 300;
                                final Widget mapBtn = OutlinedButton.icon(
                                  onPressed: () =>
                                      context.push(AppRoutes.pgMap),
                                  icon:
                                      const Icon(Icons.map_outlined, size: 18),
                                  label: const Text(
                                    'Nearby Map',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                                final Widget? dirBtn =
                                    pg.location?.hasCoordinates == true
                                        ? FilledButton.icon(
                                            onPressed: () async {
                                              final ScaffoldMessengerState
                                                  messenger =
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
                                            label: const Text(
                                              'Directions',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          )
                                        : null;

                                if (stackButtons) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      mapBtn,
                                      if (dirBtn != null) ...<Widget>[
                                        const SizedBox(height: 10),
                                        dirBtn,
                                      ],
                                    ],
                                  );
                                }

                                return Row(
                                  children: <Widget>[
                                    Expanded(child: mapBtn),
                                    if (dirBtn != null) ...<Widget>[
                                      const SizedBox(width: 10),
                                      Expanded(child: dirBtn),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_currentUser(context) != null &&
                        _currentUser(context)!.role == UserRole.user &&
                        pg.owner.id != _currentUser(context)!.id) ...<Widget>[
                      _BookingActionCard(
                        pendingBooking: _bookingProvider(context)
                            ?.activeBookingForPg(pg.id),
                        isStartingChat:
                            _chatProvider(context)?.isStartingConversation ??
                                false,
                        onBookEnquire: () => _openBookingSheet(context, pg),
                        onViewEnquiries: () =>
                            context.push(AppRoutes.myBookings),
                        onChatWithOwner: _chatProvider(context) != null
                            ? () => _openChatWithOwner(context, pg)
                            : null,
                      ),
                      const SizedBox(height: 18),
                    ],
                    PgReviewsSection(
                      pg: pg,
                      currentUser: _currentUser(context),
                      pgProvider: pgProvider,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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

class _BookingActionCard extends StatelessWidget {
  const _BookingActionCard({
    required this.pendingBooking,
    required this.onBookEnquire,
    required this.onViewEnquiries,
    this.isStartingChat = false,
    this.onChatWithOwner,
  });

  final BookingModel? pendingBooking;
  final VoidCallback onBookEnquire;
  final VoidCallback onViewEnquiries;
  final bool isStartingChat;
  final VoidCallback? onChatWithOwner;

  @override
  Widget build(BuildContext context) {
    final bool hasPending = pendingBooking != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      hasPending
                          ? 'Booking Enquiry Sent'
                          : 'Interested in this PG?',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasPending
                          ? 'Your enquiry is currently pending owner review.'
                          : 'Send your move-in date and stay details or chat with the owner.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                if (hasPending)
                  BookingStatusChip(status: pendingBooking!.status),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final bool stackButtons = box.maxWidth < 320;
                final Widget primaryAction = hasPending
                    ? OutlinedButton.icon(
                        onPressed: onViewEnquiries,
                        icon: const Icon(Icons.event_note_outlined, size: 18),
                        label: const Text(
                          'My Enquiries',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    : AnimatedPressScale(
                        child: FilledButton.icon(
                          onPressed: onBookEnquire,
                          icon:
                              const Icon(Icons.calendar_month_rounded, size: 18),
                          label: const Text(
                            'Book / Enquire',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      );

                final Widget? chatBtn = onChatWithOwner == null
                    ? null
                    : OutlinedButton.icon(
                        onPressed: isStartingChat ? null : onChatWithOwner,
                        icon: isStartingChat
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.deepBlue,
                                ),
                              )
                            : const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 18,
                              ),
                        label: const Text(
                          'Chat with Owner',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );

                if (chatBtn == null) return primaryAction;

                if (stackButtons) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      primaryAction,
                      const SizedBox(height: 10),
                      chatBtn,
                    ],
                  );
                }

                return Row(
                  children: <Widget>[
                    Expanded(child: primaryAction),
                    const SizedBox(width: 10),
                    Expanded(child: chatBtn),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingBadgeRow extends StatelessWidget {
  const _RatingBadgeRow({required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final bool hasReviews = summary.totalReviews > 0;
    final String label = hasReviews
        ? '${summary.averageRating.toStringAsFixed(1)} (${summary.totalReviews} ${summary.totalReviews == 1 ? 'review' : 'reviews'})'
        : 'No reviews yet';

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.softTeal,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.teal.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                hasReviews ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 17,
                color: const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.deepBlue,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

