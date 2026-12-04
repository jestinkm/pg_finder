import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../models/booking_model.dart';
import '../providers/booking_provider.dart';
import '../widgets/booking_widgets.dart';

class UserBookingsScreen extends StatefulWidget {
  const UserBookingsScreen({super.key});

  @override
  State<UserBookingsScreen> createState() => _UserBookingsScreenState();
}

class _UserBookingsScreenState extends State<UserBookingsScreen> {
  BookingStatus? _statusFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BookingProvider>().loadMyBookings();
    });
  }

  Future<void> _confirmCancel(
    BookingProvider provider,
    BookingModel booking,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Cancel Enquiry'),
          content: Text(
            'Are you sure you want to cancel your booking enquiry for "${booking.pg.pgName}"?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
                minimumSize: const Size(92, 40),
              ),
              child: const Text('Cancel Request'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await provider.cancelBooking(booking.id);
    if (!mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Booking enquiry cancelled'
              : (provider.actionError ?? 'Unable to cancel enquiry'),
        ),
        backgroundColor: ok ? null : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BookingProvider provider = context.watch<BookingProvider>();
    final List<BookingModel> filtered = _statusFilter == null
        ? provider.myBookings
        : provider.myBookings
            .where((BookingModel b) => b.status == _statusFilter)
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Booking Enquiries'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: provider.isLoadingMyBookings
                ? null
                : () => provider.loadMyBookings(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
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
                        label: Text('All (${provider.myBookings.length})'),
                        selected: _statusFilter == null,
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                      for (final BookingStatus s in BookingStatus.values)
                        ChoiceChip(
                          label: Text(s.apiValue),
                          selected: _statusFilter == s,
                          onSelected: (_) => setState(() => _statusFilter = s),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => provider.loadMyBookings(),
                    child: _buildBody(provider, filtered),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    BookingProvider provider,
    List<BookingModel> filtered,
  ) {
    if (provider.isLoadingMyBookings && provider.myBookings.isEmpty) {
      return const PgLoadingView(message: 'Loading your booking enquiries...');
    }

    if (provider.myBookingsError != null && provider.myBookings.isEmpty) {
      return PgErrorView(
        message: provider.myBookingsError!,
        onRetry: () => provider.loadMyBookings(),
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
                    icon: Icons.event_note_outlined,
                    title: _statusFilter == null
                        ? 'No booking enquiries yet'
                        : 'No ${_statusFilter!.apiValue.toLowerCase()} enquiries',
                    subtitle: _statusFilter == null
                        ? 'Open any PG listing and tap "Book / Enquire" to request a stay.'
                        : 'Try clearing the status filter to view other enquiries.',
                    actionLabel: _statusFilter == null ? null : 'Show All',
                    onAction: _statusFilter == null
                        ? null
                        : () => setState(() => _statusFilter = null),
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
      itemBuilder: (BuildContext context, int index) {
        final BookingModel item = filtered[index];
        return BookingEnquiryCard(
          key: ValueKey<String>('user_booking_${item.id}'),
          booking: item,
          isOwnerView: false,
          isUpdating: provider.updatingBookingId == item.id,
          onViewPg: item.pg.id.isNotEmpty
              ? () => context.push(AppRoutes.pgDetailsPath(item.pg.id))
              : null,
          onCancel: item.isPending ? () => _confirmCancel(provider, item) : null,
        );
      },
    );
  }
}
