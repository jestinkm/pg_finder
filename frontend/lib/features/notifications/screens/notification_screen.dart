import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/error_banner.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../models/app_notification.dart';
import '../providers/notification_provider.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationProvider>().loadNotifications();
    });
  }

  Future<void> _onToggleQuote(
    NotificationProvider provider,
    bool value,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await provider.toggleDailyQuote(value);
    if (!mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (value
                  ? 'Daily motivational quotes enabled'
                  : 'Daily motivational quotes disabled')
              : (provider.errorMessage ?? 'Unable to update preference'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NotificationProvider provider = context.watch<NotificationProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed:
                provider.isLoading ? null : () => provider.loadNotifications(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double horizontalPad =
                Responsive.horizontalPadding(constraints.maxWidth);

            return RefreshIndicator(
              onRefresh: () => provider.loadNotifications(),
              child: ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: 16,
                ),
                children: <Widget>[
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 660),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (!provider.isFirebaseConfigured) ...<Widget>[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Icon(
                                    Icons.info_outline_rounded,
                                    color: Color(0xFFB45309),
                                    size: 20,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Firebase google-services.json is not configured yet. Device push registration will activate automatically once Firebase is linked.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          FadeSlideEntrance(
                            child: Card(
                              margin: EdgeInsets.zero,
                              child: SwitchListTile(
                                secondary: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppTheme.softTeal,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.auto_awesome_rounded,
                                    color: AppTheme.teal,
                                  ),
                                ),
                                title: const Text(
                                  'Daily Motivational Quote',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: const Text(
                                  'Receive one uplifting quote daily (Asia/Kolkata)',
                                ),
                                value: provider.dailyQuoteEnabled,
                                onChanged: provider.isUpdatingPreference
                                    ? null
                                    : (bool value) =>
                                        _onToggleQuote(provider, value),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Notification History',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          if (provider.errorMessage != null &&
                              provider.notifications.isEmpty)
                            PgErrorView(
                              message: provider.errorMessage!,
                              onRetry: () => provider.loadNotifications(),
                            )
                          else if (provider.isLoading &&
                              provider.notifications.isEmpty)
                            const PgLoadingView(
                              message: 'Loading notifications...',
                            )
                          else if (provider.notifications.isEmpty)
                            const PgEmptyView(
                              icon: Icons.notifications_none_rounded,
                              title: 'No notifications yet',
                              subtitle:
                                  'New PG alerts and daily motivational quotes will appear here.',
                            )
                          else ...<Widget>[
                            if (provider.errorMessage != null) ...<Widget>[
                              ErrorBanner(message: provider.errorMessage!),
                              const SizedBox(height: 12),
                            ],
                            ...provider.notifications.map((
                              AppNotification item,
                            ) {
                              final bool isNewPg = (item.type == 'pg_added' ||
                                      item.type == 'new_pg') &&
                                  item.pgId != null;
                              final bool isBookingRequest =
                                  item.type == 'booking_request';
                              final bool isBookingStatus =
                                  item.type == 'booking_status';
                              final bool isChatMessage =
                                  item.type == 'chat_message' &&
                                      (item.data['conversationId']
                                              ?.toString()
                                              .isNotEmpty ??
                                          false);
                              final bool canTap = isNewPg ||
                                  isBookingRequest ||
                                  isBookingStatus ||
                                  isChatMessage;

                              final IconData leadingIcon = isNewPg
                                  ? Icons.apartment_rounded
                                  : isBookingRequest
                                      ? Icons.inbox_rounded
                                      : isBookingStatus
                                          ? Icons.event_available_rounded
                                          : isChatMessage
                                              ? Icons.chat_bubble_outline_rounded
                                              : Icons.format_quote_rounded;
                              final Color iconColor = (isNewPg ||
                                      isBookingRequest)
                                  ? AppTheme.deepBlue
                                  : AppTheme.teal;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: (isNewPg ||
                                              isBookingRequest)
                                          ? AppTheme.deepBlue
                                              .withValues(alpha: 0.12)
                                          : AppTheme.softTeal,
                                      child: Icon(leadingIcon, color: iconColor),
                                    ),
                                    title: Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(item.body),
                                    ),
                                    trailing: canTap
                                        ? const Icon(
                                            Icons.arrow_forward_ios_rounded,
                                            size: 16,
                                          )
                                        : null,
                                    onTap: canTap
                                        ? () {
                                            if (isChatMessage) {
                                              context.push(
                                                AppRoutes.chatThreadPath(
                                                  item.data['conversationId']
                                                      .toString(),
                                                ),
                                              );
                                            } else if (isBookingRequest) {
                                              final String? bookingId = item
                                                      .data['requestId']
                                                      ?.toString() ??
                                                  item.data['bookingId']
                                                      ?.toString();
                                              context.push(
                                                AppRoutes.ownerBookingsPath(
                                                  bookingId,
                                                ),
                                              );
                                            } else if (isBookingStatus) {
                                              context.push(
                                                AppRoutes.myBookings,
                                              );
                                            } else if (item.pgId != null) {
                                              context.push(
                                                AppRoutes.pgDetailsPath(
                                                  item.pgId!,
                                                ),
                                              );
                                            }
                                          }
                                        : null,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
