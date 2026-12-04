import 'dart:async';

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

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    this.initialConversation,
  });

  final String conversationId;
  final ConversationModel? initialConversation;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final ChatProvider _chatProvider;
  Timer? _typingTimer;
  String? _lastBottomMessageId;

  @override
  void initState() {
    super.initState();
    _chatProvider = context.read<ChatProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _chatProvider.openConversation(widget.conversationId);
    });
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _chatProvider.closeActiveConversation(widget.conversationId);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  void _onTextChanged(String value) {
    _chatProvider.setTyping(widget.conversationId, value.trim().isNotEmpty);
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        _chatProvider.setTyping(widget.conversationId, false);
      }
    });
  }

  Future<void> _sendMessage() async {
    final String text = _messageController.text.trim();
    if (text.isEmpty || _chatProvider.isSendingMessage) return;

    _typingTimer?.cancel();
    _chatProvider.setTyping(widget.conversationId, false);

    final bool sent = await _chatProvider.sendMessage(
      conversationId: widget.conversationId,
      text: text,
    );

    if (!mounted) return;
    if (sent) {
      _messageController.clear();
      _scrollToBottom();
    } else if (_chatProvider.actionError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_chatProvider.actionError!),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  String _formatMessageTime(DateTime? dt) {
    if (dt == null) return '';
    final DateTime local = dt.toLocal();
    final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String min = local.minute.toString().padLeft(2, '0');
    final String suffix = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final ChatProvider chatProvider = context.watch<ChatProvider>();
    final String currentUserId = context.watch<AuthProvider>().user?.id ?? '';
    final ConversationModel? conv =
        chatProvider.conversationById(widget.conversationId) ??
            widget.initialConversation;
    final ChatParticipant? other =
        conv?.counterpartFor(currentUserId);
    final List<ChatMessageModel> messages =
        chatProvider.messagesFor(widget.conversationId);
    final bool otherTyping = chatProvider.isOtherTyping(widget.conversationId);

    final String? latestId = messages.isNotEmpty ? messages.last.id : null;
    if (latestId != null && latestId != _lastBottomMessageId) {
      _lastBottomMessageId = latestId;
      _scrollToBottom();
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: (conv != null && conv.pg.id.isNotEmpty)
              ? () => context.push(AppRoutes.pgDetailsPath(conv.pg.id))
              : null,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  other?.name ?? 'Conversation',
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  otherTyping
                      ? 'Typing...'
                      : (conv?.pg.pgName ?? 'PG Chat'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: otherTyping
                            ? AppTheme.teal
                            : AppTheme.textSecondary,
                        fontWeight:
                            otherTyping ? FontWeight.w600 : FontWeight.w400,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: chatProvider.isLoadingMessages
                ? null
                : () => chatProvider.openConversation(widget.conversationId),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (!chatProvider.isSocketConnected)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: const Color(0xFFFEF3C7),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.wifi_off_rounded,
                      size: 16,
                      color: Color(0xFF92400E),
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Live socket disconnected. Messages still deliver via API.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF92400E),
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _buildMessagesBody(
                context,
                chatProvider,
                messages,
                currentUserId,
                conv,
              ),
            ),
            _MessageComposer(
              controller: _messageController,
              isSending: chatProvider.isSendingMessage,
              onChanged: _onTextChanged,
              onSend: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagesBody(
    BuildContext context,
    ChatProvider chatProvider,
    List<ChatMessageModel> messages,
    String currentUserId,
    ConversationModel? conv,
  ) {
    if (chatProvider.isLoadingMessages && messages.isEmpty) {
      return const PgLoadingView(message: 'Loading chat history...');
    }

    if (chatProvider.messagesError != null && messages.isEmpty) {
      return PgErrorView(
        message: chatProvider.messagesError!,
        onRetry: () => chatProvider.openConversation(widget.conversationId),
      );
    }

    if (messages.isEmpty) {
      return PgEmptyView(
        icon: Icons.forum_outlined,
        title: 'Start the conversation',
        subtitle: conv != null
            ? 'Send a message about "${conv.pg.pgName}" to get started.'
            : 'Send your first message below.',
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double horizontalPad =
            Responsive.horizontalPadding(constraints.maxWidth);
        final double maxBubbleWidth =
            (constraints.maxWidth * 0.78).clamp(200.0, 480.0);
        final bool otherTyping = chatProvider.isOtherTyping(widget.conversationId);
        final bool hasMore = chatProvider.hasMoreMessages(widget.conversationId);
        final bool showHeader = hasMore || chatProvider.isLoadingEarlier;
        final int offset = showHeader ? 1 : 0;

        return ListView.builder(
          controller: _scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(horizontalPad, 12, horizontalPad, 12),
          itemCount: messages.length + offset + (otherTyping ? 1 : 0),
          itemBuilder: (BuildContext context, int index) {
            if (showHeader && index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Center(
                  child: chatProvider.isLoadingEarlier
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton.icon(
                          onPressed: () => chatProvider
                              .loadEarlierMessages(widget.conversationId),
                          icon: const Icon(Icons.history_rounded, size: 18),
                          label: const Text('Load earlier messages'),
                        ),
                ),
              );
            }
            if (otherTyping && index == messages.length + offset) {
              return const FadeSlideEntrance(
                duration: Duration(milliseconds: 200),
                beginOffset: Offset(-0.04, 0.02),
                child: AnimatedTypingIndicator(),
              );
            }
            final ChatMessageModel msg = messages[index - offset];
            final bool isMine = msg.sender.id == currentUserId;

            return FadeSlideEntrance(
              key: ValueKey<String>('msg_${msg.id}'),
              duration: const Duration(milliseconds: 220),
              beginOffset: Offset(isMine ? 0.06 : -0.06, 0.02),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Align(
                  alignment:
                      isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isMine ? AppTheme.deepBlue : AppTheme.surface,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(16),
                          topRight: const Radius.circular(16),
                          bottomLeft: Radius.circular(isMine ? 16 : 4),
                          bottomRight: Radius.circular(isMine ? 4 : 16),
                        ),
                        border: isMine
                            ? null
                            : Border.all(color: AppTheme.borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              msg.text,
                              style: TextStyle(
                                color:
                                    isMine ? Colors.white : AppTheme.textPrimary,
                                fontSize: 14.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _formatMessageTime(msg.createdAt),
                                style: TextStyle(
                                  color: isMine
                                      ? Colors.white.withValues(alpha: 0.75)
                                      : AppTheme.textSecondary,
                                  fontSize: 10.5,
                                ),
                              ),
                              if (isMine) ...<Widget>[
                                const SizedBox(width: 4),
                                Icon(
                                  msg.isRead
                                      ? Icons.done_all_rounded
                                      : Icons.done_rounded,
                                  size: 14,
                                  color: msg.isRead
                                      ? const Color(0xFF5EEAD4)
                                      : Colors.white.withValues(alpha: 0.7),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _MessageComposer extends StatelessWidget {
  const _MessageComposer({
    required this.controller,
    required this.isSending,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Write a message...',
                filled: true,
                fillColor: AppTheme.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(color: AppTheme.borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(color: AppTheme.borderColor),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          AnimatedPressScale(
            enabled: !isSending,
            child: IconButton.filled(
              tooltip: 'Send',
              onPressed: isSending ? null : onSend,
              style: IconButton.styleFrom(
                minimumSize: const Size(46, 46),
                backgroundColor: AppTheme.teal,
                foregroundColor: Colors.white,
              ),
              icon: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                transitionBuilder: (Widget child, Animation<double> anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: isSending
                    ? const SizedBox(
                        key: ValueKey<String>('sending'),
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        key: ValueKey<String>('send'),
                        size: 20,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
