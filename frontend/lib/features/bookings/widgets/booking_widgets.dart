import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/error_banner.dart';
import '../models/booking_model.dart';
import '../providers/booking_provider.dart';

const List<String> _kBookingMonths = <String>[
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

String formatBookingDate(DateTime? date) {
  if (date == null) return 'Not specified';
  final DateTime local = date.toLocal();
  final String d = local.day.toString().padLeft(2, '0');
  final String m = _kBookingMonths[local.month - 1];
  return '$d $m ${local.year}';
}

/// Colored status pill matching [BookingStatus].
class BookingStatusChip extends StatelessWidget {
  const BookingStatusChip({
    super.key,
    required this.status,
  });

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (status) {
      BookingStatus.pending => (
          const Color(0xFFFEF3C7),
          const Color(0xFF92400E),
          Icons.schedule_rounded,
        ),
      BookingStatus.accepted => (
          const Color(0xFFD1FAE5),
          const Color(0xFF065F46),
          Icons.check_circle_outline_rounded,
        ),
      BookingStatus.rejected => (
          const Color(0xFFFEE2E2),
          const Color(0xFF991B1B),
          Icons.cancel_outlined,
        ),
      BookingStatus.cancelled => (
          const Color(0xFFE2E8F0),
          const Color(0xFF475569),
          Icons.block_rounded,
        ),
    };

    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      transitionBuilder: (Widget child, Animation<double> animation) =>
          ScaleTransition(scale: animation, child: child),
      child: Container(
        key: ValueKey<BookingStatus>(status),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              status.apiValue,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared responsive card rendering a booking / enquiry for either user view
/// (PG info + Cancel button on Pending) or owner view (Applicant + PG +
/// Accept / Reject buttons on Pending).
class BookingEnquiryCard extends StatelessWidget {
  const BookingEnquiryCard({
    super.key,
    required this.booking,
    required this.isOwnerView,
    this.isHighlighted = false,
    this.isUpdating = false,
    this.onViewPg,
    this.onCancel,
    this.onAccept,
    this.onReject,
  });

  final BookingModel booking;
  final bool isOwnerView;
  final bool isHighlighted;
  final bool isUpdating;
  final VoidCallback? onViewPg;
  final VoidCallback? onCancel;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: isHighlighted
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: AppTheme.teal, width: 2),
            )
          : null,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool isNarrow = constraints.maxWidth < 300;
          final double pad = isNarrow ? 14 : 18;

          return Padding(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isNarrow
                            ? constraints.maxWidth - pad * 2
                            : constraints.maxWidth * 0.62,
                      ),
                      child: InkWell(
                        onTap: onViewPg,
                        borderRadius: BorderRadius.circular(8),
                        child: Text(
                          booking.pg.pgName,
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 16.5,
                            color: AppTheme.deepBlue,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    BookingStatusChip(status: booking.status),
                  ],
                ),
                if (booking.pg.address.isNotEmpty) ...<Widget>[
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
                          booking.pg.address,
                          style: textTheme.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                if (isOwnerView) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.softTeal.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Applicant Details',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppTheme.deepBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _DetailLine(
                          icon: Icons.person_outline_rounded,
                          text: booking.user.name,
                        ),
                        if (booking.user.phone != null &&
                            booking.user.phone!.isNotEmpty)
                          _DetailLine(
                            icon: Icons.phone_outlined,
                            text: booking.user.phone!,
                          ),
                        if (booking.user.email != null &&
                            booking.user.email!.isNotEmpty)
                          _DetailLine(
                            icon: Icons.email_outlined,
                            text: booking.user.email!,
                          ),
                        if (booking.user.occupation != null &&
                            booking.user.occupation!.isNotEmpty)
                          _DetailLine(
                            icon: Icons.work_outline_rounded,
                            text: booking.user.occupation == 'studying'
                                ? 'Student'
                                : 'Employee',
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else if (booking.owner.name.isNotEmpty) ...<Widget>[
                  _DetailLine(
                    icon: Icons.real_estate_agent_outlined,
                    text:
                        'Owner: ${booking.owner.name}${booking.owner.phone != null && booking.owner.phone!.isNotEmpty ? ' • ${booking.owner.phone}' : ''}',
                  ),
                  const SizedBox(height: 6),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _MetaChip(
                      icon: Icons.calendar_today_outlined,
                      label: 'Move-in: ${formatBookingDate(booking.moveInDate)}',
                    ),
                    _MetaChip(
                      icon: Icons.timelapse_rounded,
                      label: booking.duration,
                    ),
                    if (booking.createdAt != null)
                      _MetaChip(
                        icon: Icons.access_time_rounded,
                        label: 'Sent ${formatBookingDate(booking.createdAt)}',
                      ),
                  ],
                ),
                if (booking.message.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isOwnerView ? 'Applicant Message' : 'Your Message',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          booking.message,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (booking.ownerResponseNote != null &&
                    booking.ownerResponseNote!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.softTeal.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.teal.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Owner Note',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppTheme.deepBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          booking.ownerResponseNote!,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                AnimatedSize(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: (booking.isPending || onViewPg != null)
                        ? Padding(
                            key: ValueKey<String>(
                              'actions_${booking.id}_${booking.status.apiValue}_$isOwnerView',
                            ),
                            padding: const EdgeInsets.only(top: 14),
                            child: _buildActions(isNarrow),
                          )
                        : SizedBox.shrink(
                            key: ValueKey<String>(
                              'actions_empty_${booking.id}_${booking.status.apiValue}',
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActions(bool isNarrow) {
    if (isOwnerView && booking.isPending) {
      final Widget rejectBtn = AnimatedPressScale(
        enabled: !isUpdating,
        child: OutlinedButton.icon(
          onPressed: isUpdating ? null : onReject,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(42),
            foregroundColor: AppTheme.errorColor,
            side: const BorderSide(color: AppTheme.errorColor),
          ),
          icon: const Icon(Icons.close_rounded, size: 18),
          label: const Text('Reject'),
        ),
      );
      final Widget acceptBtn = AnimatedPressScale(
        enabled: !isUpdating,
        child: FilledButton.icon(
          onPressed: isUpdating ? null : onAccept,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(42),
            backgroundColor: AppTheme.teal,
          ),
          icon: isUpdating
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 18),
          label: const Text('Accept'),
        ),
      );

      if (isNarrow) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            acceptBtn,
            const SizedBox(height: 8),
            rejectBtn,
          ],
        );
      }

      return Row(
        children: <Widget>[
          Expanded(child: rejectBtn),
          const SizedBox(width: 10),
          Expanded(child: acceptBtn),
        ],
      );
    }

    final List<Widget> buttons = <Widget>[
      if (onViewPg != null)
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onViewPg,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(42),
            ),
            icon: const Icon(Icons.apartment_outlined, size: 18),
            label: const Text(
              'View PG',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      if (!isOwnerView && booking.isPending && onCancel != null)
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isUpdating ? null : onCancel,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(42),
              foregroundColor: AppTheme.errorColor,
              side: const BorderSide(color: AppTheme.errorColor),
            ),
            icon: isUpdating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.errorColor,
                    ),
                  )
                : const Icon(Icons.cancel_outlined, size: 18),
            label: const Text(
              'Cancel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
    ];

    if (buttons.isEmpty) return const SizedBox.shrink();
    if (buttons.length == 1) {
      return Row(children: buttons);
    }
    return Row(
      children: <Widget>[
        buttons[0],
        const SizedBox(width: 10),
        buttons[1],
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15, color: AppTheme.teal),
          ),
          const SizedBox(width: 6),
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

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: AppTheme.teal),
          const SizedBox(width: 5),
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

/// Modal bottom sheet for submitting a PG booking / enquiry request.
class BookingEnquirySheet extends StatefulWidget {
  const BookingEnquirySheet({
    super.key,
    required this.pgId,
    required this.pgName,
  });

  final String pgId;
  final String pgName;

  @override
  State<BookingEnquirySheet> createState() => _BookingEnquirySheetState();
}

class _BookingEnquirySheetState extends State<BookingEnquirySheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _durationController =
      TextEditingController(text: '6 months');
  final TextEditingController _messageController = TextEditingController();

  DateTime? _moveInDate;
  String? _localError;
  bool _submitted = false;

  static const List<String> _durationPresets = <String>[
    '1 month',
    '3 months',
    '6 months',
    '1 year',
  ];

  @override
  void initState() {
    super.initState();
    final DateTime defaultMoveIn = DateTime.now().add(const Duration(days: 3));
    _moveInDate = defaultMoveIn;
    _dateController.text = defaultMoveIn.toIso8601String().split('T').first;
  }

  @override
  void dispose() {
    _dateController.dispose();
    _durationController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickMoveInDate() async {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _moveInDate ?? today,
      firstDate: today,
      lastDate: DateTime(now.year + 2, now.month, now.day),
    );

    if (picked != null) {
      setState(() {
        _moveInDate = picked;
        _dateController.text = picked.toIso8601String().split('T').first;
      });
    }
  }

  Future<void> _submit() async {
    final BookingProvider provider = context.read<BookingProvider>();
    if (provider.isSubmitting) return;

    if (!(_formKey.currentState?.validate() ?? false) || _moveInDate == null) {
      return;
    }

    setState(() => _localError = null);

    final bool ok = await provider.submitBooking(
      pgId: widget.pgId,
      moveInDate: _moveInDate!,
      duration: _durationController.text,
      message: _messageController.text,
    );

    if (!mounted) return;
    if (ok) {
      setState(() => _submitted = true);
      final int delayMs = MediaQuery.disableAnimationsOf(context) ? 120 : 380;
      await Future<void>.delayed(Duration(milliseconds: delayMs));
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop(true);
      }
    } else {
      setState(() {
        _localError =
            provider.actionError ?? 'Could not submit enquiry. Please retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final BookingProvider provider = context.watch<BookingProvider>();
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);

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
                'Book / Enquire',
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
              TextFormField(
                controller: _dateController,
                readOnly: true,
                onTap: provider.isSubmitting ? null : _pickMoveInDate,
                decoration: const InputDecoration(
                  labelText: 'Preferred Move-in Date',
                  prefixIcon: Icon(Icons.calendar_today_outlined, size: 20),
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Select a preferred move-in date';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Text(
                'Stay Duration',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _durationPresets.map((String preset) {
                  final bool selected =
                      _durationController.text.trim().toLowerCase() ==
                          preset.toLowerCase();
                  return ChoiceChip(
                    label: Text(preset),
                    selected: selected,
                    onSelected: provider.isSubmitting
                        ? null
                        : (_) => setState(() {
                              _durationController.text = preset;
                            }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _durationController,
                enabled: !provider.isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Duration',
                  hintText: 'e.g. 6 months',
                  prefixIcon: Icon(Icons.timelapse_rounded, size: 20),
                ),
                validator: (String? value) {
                  final String trimmed = value?.trim() ?? '';
                  if (trimmed.length < 2) {
                    return 'Enter a stay duration (min 2 characters)';
                  }
                  if (trimmed.length > 80) {
                    return 'Duration cannot exceed 80 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _messageController,
                enabled: !provider.isSubmitting,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Message to Owner (Optional)',
                  hintText:
                      'Mention preferred sharing type, visit timing, or questions...',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
                transitionBuilder: (Widget child, Animation<double> anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: _submitted
                    ? Container(
                        key: const ValueKey<String>('enquiry_submitted'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.softTeal,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.teal.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.check_circle_rounded,
                              color: AppTheme.teal,
                              size: 22,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Enquiry Sent!',
                              style: TextStyle(
                                color: AppTheme.deepBlue,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      )
                    : AnimatedPressScale(
                        key: const ValueKey<String>('enquiry_submit_btn'),
                        enabled: !provider.isSubmitting,
                        child: FilledButton.icon(
                          onPressed: provider.isSubmitting ? null : _submit,
                          icon: provider.isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            provider.isSubmitting
                                ? 'Submitting...'
                                : 'Send Enquiry',
                          ),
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

/// Result returned from [BookingResponseDialog] when an owner confirms an
/// Accept or Reject action.
class BookingResponseResult {
  const BookingResponseResult({this.note = ''});

  final String note;
}

/// Lifecycle-safe confirmation dialog for accepting or rejecting a booking
/// enquiry. Owns and disposes its [TextEditingController] inside [State.dispose]
/// after the dialog route has completely exited.
class BookingResponseDialog extends StatefulWidget {
  const BookingResponseDialog({
    super.key,
    required this.booking,
    required this.accept,
  });

  final BookingModel booking;
  final bool accept;

  static Future<BookingResponseResult?> show(
    BuildContext context, {
    required BookingModel booking,
    required bool accept,
  }) {
    return showDialog<BookingResponseResult>(
      context: context,
      builder: (_) => BookingResponseDialog(
        booking: booking,
        accept: accept,
      ),
    );
  }

  @override
  State<BookingResponseDialog> createState() => _BookingResponseDialogState();
}

class _BookingResponseDialogState extends State<BookingResponseDialog> {
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool accept = widget.accept;
    return AlertDialog(
      title: Text(accept ? 'Accept Booking Enquiry' : 'Reject Booking Enquiry'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              accept
                  ? 'Accept ${widget.booking.user.name}\'s enquiry for "${widget.booking.pg.pgName}"?'
                  : 'Reject ${widget.booking.user.name}\'s enquiry for "${widget.booking.pg.pgName}"?',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 2,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Note for applicant (optional)',
                hintText: 'e.g. Visit tomorrow at 11 AM or room unavailable',
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            BookingResponseResult(note: _noteController.text),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: accept ? AppTheme.teal : AppTheme.errorColor,
            minimumSize: const Size(92, 40),
          ),
          child: Text(accept ? 'Accept' : 'Reject'),
        ),
      ],
    );
  }
}
