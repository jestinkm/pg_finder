import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../auth/providers/auth_provider.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../models/chat_model.dart';
import '../providers/chat_provider.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().loadConversations();
    });
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final DateTime local = dt.toLocal();
    final DateTime now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final String min = local.minute.toString().padLeft(2, '0');
      final String suffix = local.hour >= 12 ? 'PM' : 'AM';
      return '$hour12:$min $suffix';
    }
    const List<String> months = <String>[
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
    return '${local.day.toString().padLeft(2, '0')} ${months[local.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final ChatProvider chatProvider = context.watch<ChatProvider>();
    final String currentUserId = context.watch<AuthProvider>().user?.id ?? '';
    final List<ConversationModel> conversations = chatProvider.conversations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: _ConnectionBadge(isConnected: chatProvider.isSocketConnected),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: chatProvider.isLoadingConversations
                ? null
                : () => chatProvider.loadConversations(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => chatProvider.loadConversations(),
          child: _buildBody(context, chatProvider, conversations, currentUserId),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ChatProvider chatProvider,
    List<ConversationModel> conversations,
    String currentUserId,
  ) {
    if (chatProvider.isLoadingConversations && conversations.isEmpty) {
      return const PgLoadingView(message: 'Loading conversations...');
    }

    if (chatProvider.conversationsError != null && conversations.isEmpty) {
      return PgErrorView(
        message: chatProvider.conversationsError!,
        onRetry: () => chatProvider.loadConversations(),
      );
    }

    if (conversations.isEmpty) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          return ListView(
            children: <Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: const Center(
                  child: PgEmptyView(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'No conversations yet',
                    subtitle:
                        'Start a chat from any PG Details screen to ask questions directly in real time.',
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double horizontalPad =
            Responsive.horizontalPadding(constraints.maxWidth);

        return ListView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 10, horizontalPad, 24),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int index = 0;
                        index < conversations.length;
                        index++) ...<Widget>[
                      FadeSlideEntrance(
                        delay: Duration(
                          milliseconds: (index * 30).clamp(0, 180),
                        ),
                        child: _ConversationTile(
                          conversation: conversations[index],
                          currentUserId: currentUserId,
                          timeLabel: _formatTime(
                            conversations[index].lastMessageAt ??
                                conversations[index].updatedAt,
                          ),
                          onTap: () => context.push(
                            AppRoutes.chatThreadPath(conversations[index].id),
                            extra: conversations[index],
                          ),
                        ),
                      ),
                      if (index < conversations.length - 1)
                        const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ConnectionBadge extends StatelessWidget {
  const _ConnectionBadge({required this.isConnected});

  final bool isConnected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isConnected
            ? const Color(0xFFD1FAE5)
            : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.circle,
            size: 8,
            color: isConnected
                ? const Color(0xFF059669)
                : const Color(0xFFD97706),
          ),
          const SizedBox(width: 5),
          Text(
            isConnected ? 'Live' : 'Offline',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isConnected
                  ? const Color(0xFF065F46)
                  : const Color(0xFF92400E),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.currentUserId,
    required this.timeLabel,
    required this.onTap,
  });

  final ConversationModel conversation;
  final String currentUserId;
  final String timeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ChatParticipant other = conversation.counterpartFor(currentUserId);
    final int unread = conversation.unreadCountFor(currentUserId);
    final String initial = other.name.trim().isNotEmpty
        ? other.name.trim()[0].toUpperCase()
        : 'P';
    final String preview = conversation.lastMessageText.trim().isNotEmpty
        ? conversation.lastMessageText.trim()
        : 'Tap to start chatting about ${conversation.pg.pgName}';

    return AnimatedPressScale(
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppTheme.softTeal,
                  child: other.profilePicture != null &&
                          other.profilePicture!.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            other.profilePicture!,
                            width: 48,
                            height: 48,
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
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.deepBlue,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              other.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontSize: 15.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (timeLabel.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 8),
                            Text(
                              timeLabel,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: unread > 0
                                        ? AppTheme.teal
                                        : AppTheme.textSecondary,
                                    fontWeight: unread > 0
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.softTeal,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          conversation.pg.pgName,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepBlue,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              preview,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: unread > 0
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary,
                                    fontWeight: unread > 0
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (unread > 0) ...<Widget>[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.teal,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
