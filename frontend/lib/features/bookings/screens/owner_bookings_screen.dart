import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../models/booking_model.dart';
import '../providers/booking_provider.dart';
import '../widgets/booking_widgets.dart';

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({super.key});

  @override
  State<OwnerBookingsScreen> createState() => _OwnerBookingsScreenState();
}

class _OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  BookingStatus? _statusFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BookingProvider>().loadOwnerBookings();
    });
  }

  Future<void> _respondToRequest(
    BookingProvider provider,
    BookingModel booking, {
    required bool accept,
  }) async {
    final TextEditingController noteController = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(accept ? 'Accept Booking Enquiry' : 'Reject Booking Enquiry'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                accept
                    ? 'Accept ${booking.user.name}\'s enquiry for "${booking.pg.pgName}"?'
                    : 'Reject ${booking.user.name}\'s enquiry for "${booking.pg.pgName}"?',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                maxLines: 2,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Note for applicant (optional)',
                  hintText: 'e.g. Visit tomorrow at 11 AM or room unavailable',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: accept ? AppTheme.teal : AppTheme.errorColor,
                minimumSize: const Size(92, 40),
              ),
              child: Text(accept ? 'Accept' : 'Reject'),
            ),
          ],
        );
      },
    );

    final String note = noteController.text;
    noteController.dispose();

    if (confirmed != true || !mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await provider.respondToBooking(
      bookingId: booking.id,
      accept: accept,
      ownerResponseNote: note,
    );
    if (!mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (accept
                  ? 'Booking enquiry accepted'
                  : 'Booking enquiry rejected')
              : (provider.actionError ?? 'Unable to update booking status'),
        ),
        backgroundColor: ok ? null : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BookingProvider provider = context.watch<BookingProvider>();
    final BookingCounts counts = provider.ownerCounts;
    final List<BookingModel> filtered = _statusFilter == null
        ? provider.ownerBookings
        : provider.ownerBookings
            .where((BookingModel b) => b.status == _statusFilter)
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Requests'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: provider.isLoadingOwnerBookings
                ? null
                : () => provider.loadOwnerBookings(),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      FadeSlideEntrance(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.deepBlue,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Wrap(
                            spacing: 14,
                            runSpacing: 10,
                            alignment: WrapAlignment.spaceAround,
                            children: <Widget>[
                              _CountStat(
                                label: 'Pending',
                                value: counts.pending,
                                accent: const Color(0xFFFBBF24),
                              ),
                              _CountStat(
                                label: 'Accepted',
                                value: counts.accepted,
                                accent: const Color(0xFF5EEAD4),
                              ),
                              _CountStat(
                                label: 'Rejected',
                                value: counts.rejected,
                                accent: const Color(0xFFFCA5A5),
                              ),
                              _CountStat(
                                label: 'Total',
                                value: counts.total,
                                accent: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          ChoiceChip(
                            label: Text('All (${counts.total})'),
                            selected: _statusFilter == null,
                            onSelected: (_) =>
                                setState(() => _statusFilter = null),
                          ),
                          for (final BookingStatus s in BookingStatus.values)
                            ChoiceChip(
                              label: Text(s.apiValue),
                              selected: _statusFilter == s,
                              onSelected: (_) =>
                                  setState(() => _statusFilter = s),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => provider.loadOwnerBookings(),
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
    if (provider.isLoadingOwnerBookings && provider.ownerBookings.isEmpty) {
      return const PgLoadingView(message: 'Loading incoming booking requests...');
    }

    if (provider.ownerBookingsError != null && provider.ownerBookings.isEmpty) {
      return PgErrorView(
        message: provider.ownerBookingsError!,
        onRetry: () => provider.loadOwnerBookings(),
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
                    icon: Icons.inbox_outlined,
                    title: _statusFilter == null
                        ? 'No booking requests yet'
                        : 'No ${_statusFilter!.apiValue.toLowerCase()} requests',
                    subtitle: _statusFilter == null
                        ? 'Enquiries submitted by PG seekers for your listings will appear here.'
                        : 'Switch filter to view other booking requests.',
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
          booking: item,
          isOwnerView: true,
          isUpdating: provider.updatingBookingId == item.id,
          onViewPg: item.pg.id.isNotEmpty
              ? () => context.push(AppRoutes.pgDetailsPath(item.pg.id))
              : null,
          onAccept: item.isPending
              ? () => _respondToRequest(provider, item, accept: true)
              : null,
          onReject: item.isPending
              ? () => _respondToRequest(provider, item, accept: false)
              : null,
        );
      },
    );
  }
}

class _CountStat extends StatelessWidget {
  const _CountStat({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final int value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '$value',
          style: TextStyle(
            color: accent,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
