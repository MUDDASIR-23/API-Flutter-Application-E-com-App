import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../data/sath_repository.dart';
import '../../models/chat.dart';
import '../../models/meetup.dart';
import '../../models/report.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../../widgets/safety_actions.dart';
import '../../widgets/user_avatar.dart';

enum _ChatMenuAction { reportUser, blockUser }

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.user,
    required this.chatId,
    this.meetupId,
    this.title,
  });

  final SathUser user;
  final String chatId;
  final String? meetupId;
  final String? title;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _sending = false;
  bool _readMarkerBusy = false;
  int _lastMessageCount = -1;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String? _otherUid(Chat? chat) {
    for (final id in chat?.participantIds ?? const <String>[]) {
      if (id != widget.user.uid) return id;
    }
    return null;
  }

  String _otherName(Chat? chat, String? otherUid) {
    if (chat != null && otherUid != null) {
      final name = chat.participantNames[otherUid];
      if (name != null && name.trim().isNotEmpty) return name;
    }
    return widget.title ?? 'Chat';
  }

  String _otherPhoto(Chat? chat, String? otherUid) {
    if (chat == null || otherUid == null) return '';
    return chat.participantPhotos[otherUid] ?? '';
  }

  void _markReadIfNeeded(List<ChatMessage> messages) {
    if (_readMarkerBusy) return;
    final hasUnread = messages.any(
      (message) =>
          message.senderId != widget.user.uid &&
          !message.isReadBy(widget.user.uid),
    );
    if (!hasUnread) return;
    _readMarkerBusy = true;
    final repo = AppScope.of(context).repository;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await repo.markChatRead(widget.chatId, widget.user.uid);
      } catch (_) {
        // Read receipts are best-effort; never block the chat UI.
      } finally {
        _readMarkerBusy = false;
      }
    });
  }

  void _scheduleScroll(int count, {bool force = false}) {
    if (!force && count == _lastMessageCount) return;
    _lastMessageCount = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await AppScope.of(context).repository.sendMessage(
        chatId: widget.chatId,
        senderId: widget.user.uid,
        text: text,
      );
      _controller.clear();
      if (mounted) setState(() {});
      _scheduleScroll(_lastMessageCount, force: true);
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openMessageActions(
    ChatMessage message,
    String? otherUid,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: sheetContext.borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy message'),
                onTap: () => Navigator.of(sheetContext).pop('copy'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: AppColors.danger,
                ),
                title: const Text('Report message'),
                subtitle: const Text('Send this message to moderators'),
                onTap: () => Navigator.of(sheetContext).pop('report'),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: message.text));
      if (mounted) showSathSnack(context, 'Message copied.');
      return;
    }
    if (action == 'report' && otherUid != null) {
      await showReportSheet(
        context,
        targetUserId: otherUid,
        targetType: ReportTargetType.message,
        targetId: message.id,
        contextLabel: 'Message: "${_preview(message.text)}"',
      );
    }
  }

  Future<void> _handleMenu(
    _ChatMenuAction action,
    String otherUid,
    String name,
  ) async {
    switch (action) {
      case _ChatMenuAction.reportUser:
        await showReportSheet(
          context,
          targetUserId: otherUid,
          targetType: ReportTargetType.user,
          contextLabel: 'Chat with $name',
        );
        break;
      case _ChatMenuAction.blockUser:
        final blocked = await confirmBlockUser(
          context,
          blockedUid: otherUid,
          name: name,
        );
        if (blocked && mounted) Navigator.of(context).pop();
        break;
    }
  }

  String _preview(String text) =>
      text.length > 120 ? '${text.substring(0, 120)}…' : text;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return StreamBuilder<Chat?>(
      stream: repo.watchChat(widget.chatId),
      builder: (context, chatSnapshot) {
        final chat = chatSnapshot.data;
        final otherUid = _otherUid(chat);
        final name = _otherName(chat, otherUid);
        final meetupId = widget.meetupId ?? chat?.meetupId;
        return StreamBuilder<Meetup?>(
          stream: meetupId == null
              ? const Stream<Meetup?>.empty()
              : repo.watchMeetup(meetupId),
          builder: (context, meetupSnapshot) {
            final meetup = meetupSnapshot.hasError ? null : meetupSnapshot.data;
            final closed = meetup != null && !meetup.isActive;
            return Scaffold(
              appBar: AppBar(
                titleSpacing: 0,
                title: Row(
                  children: [
                    UserAvatar(
                      name: name,
                      photoUrl: _otherPhoto(chat, otherUid),
                      size: 38,
                      borderWidth: 1.5,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.inkColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            closed
                                ? 'Meetup closed · read-only'
                                : 'Private meetup chat',
                            style: TextStyle(
                              color: closed
                                  ? AppColors.danger
                                  : context.mutedColor,
                              fontSize: 10.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (otherUid != null)
                    PopupMenuButton<_ChatMenuAction>(
                      tooltip: 'Safety options',
                      onSelected: (action) =>
                          _handleMenu(action, otherUid, name),
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: _ChatMenuAction.reportUser,
                          child: Text('Report user'),
                        ),
                        PopupMenuItem(
                          value: _ChatMenuAction.blockUser,
                          child: Text('Block user'),
                        ),
                      ],
                    ),
                ],
              ),
              body: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const _ChatSafetyBanner(),
                    Expanded(
                      child: chatSnapshot.hasError
                          ? ErrorState(message: chatSnapshot.error.toString())
                          : chat == null
                          ? const SathLoader(label: 'Opening chat…')
                          : _buildMessages(
                              repo: repo,
                              chat: chat,
                              otherUid: otherUid,
                              closed: closed,
                            ),
                    ),
                    if (chatSnapshot.hasError || chat == null)
                      const SizedBox.shrink()
                    else if (closed)
                      const _ReadOnlyComposer()
                    else
                      _Composer(
                        controller: _controller,
                        name: name,
                        sending: _sending,
                        onSend: _send,
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMessages({
    required SathRepository repo,
    required Chat chat,
    required String? otherUid,
    required bool closed,
  }) {
    return StreamBuilder<List<ChatMessage>>(
      stream: repo.watchMessages(widget.chatId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SathLoader(label: 'Loading messages…');
        }
        if (snapshot.hasError) {
          return ErrorState(message: snapshot.error.toString());
        }
        final messages = snapshot.data ?? const <ChatMessage>[];
        if (messages.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Text('👋', style: TextStyle(fontSize: 30)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'You\'re connected',
                    style: TextStyle(
                      color: context.inkColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    closed
                        ? 'This meetup is closed, so there are no messages to show.'
                        : 'Say hi, agree on a busy public place, and confirm your plan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.mutedColor,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        _markReadIfNeeded(messages);
        _scheduleScroll(messages.length);
        return ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final message = messages[index];
            final previous = index == 0 ? null : messages[index - 1];
            final showDate =
                previous == null || !_sameDay(previous.sentAt, message.sentAt);
            final mine = message.senderId == widget.user.uid;
            final seen =
                mine && message.readBy.any((id) => id != widget.user.uid);
            return Column(
              children: [
                if (showDate) _DateChip(label: _dateLabel(message.sentAt)),
                _MessageBubble(
                  message: message,
                  mine: mine,
                  seen: seen,
                  onLongPress: () => _openMessageActions(message, otherUid),
                ),
              ],
            );
          },
        );
      },
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dateLabel(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(time.year, time.month, time.day);
    final diff = date.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == -1) return 'Yesterday';
    return SathFormat.shortDate(time);
  }
}

class _ChatSafetyBanner extends StatelessWidget {
  const _ChatSafetyBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.mint.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_outlined, size: 14, color: AppColors.success),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              'Keep chats in Alongside until you trust each other. Never share bank details or your address.',
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 9.8,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: context.cardHighColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: context.mutedColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.mine,
    required this.seen,
    required this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;
  final bool seen;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final timeColor = mine
        ? Colors.white.withValues(alpha: 0.62)
        : context.mutedColor;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
        child: GestureDetector(
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.76,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(13, 9, 13, 8),
              decoration: BoxDecoration(
                gradient: mine ? AppColors.brandGradient : null,
                color: mine ? null : context.cardColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 5),
                  bottomRight: Radius.circular(mine ? 5 : 18),
                ),
                border: mine ? null : Border.all(color: context.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: TextStyle(
                      color: mine ? Colors.white : context.inkColor,
                      fontSize: 13.5,
                      height: 1.42,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        SathFormat.messageTime(message.sentAt),
                        style: TextStyle(
                          color: timeColor,
                          fontSize: 9.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (mine) ...[
                        const SizedBox(width: 5),
                        Icon(
                          seen ? Icons.done_all_rounded : Icons.done_rounded,
                          size: 13,
                          color: seen
                              ? AppColors.mint
                              : Colors.white.withValues(alpha: 0.62),
                        ),
                        if (seen) ...[
                          const SizedBox(width: 3),
                          Text(
                            'Seen',
                            style: TextStyle(
                              color: AppColors.mint.withValues(alpha: 0.95),
                              fontSize: 8.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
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
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.name,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final String name;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final canSend = controller.text.trim().isNotEmpty && !sending;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: context.borderColor),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(top: BorderSide(color: context.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: 'Message $name…',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  border: outline,
                  enabledBorder: outline,
                  focusedBorder: outline.copyWith(
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.4,
                    ),
                  ),
                ),
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 46,
              height: 46,
              child: Material(
                color: canSend ? AppColors.primary : context.cardHighColor,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: canSend ? onSend : null,
                  child: Center(
                    child: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            Icons.send_rounded,
                            size: 20,
                            color: canSend ? Colors.white : context.mutedColor,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadOnlyComposer extends StatelessWidget {
  const _ReadOnlyComposer();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(top: BorderSide(color: context.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 14,
              color: context.mutedColor,
            ),
            const SizedBox(width: 6),
            Text(
              'This meetup is closed — the chat is read-only.',
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 10.8,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
