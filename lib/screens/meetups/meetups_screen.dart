import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../models/meetup.dart';
import '../../models/meetup_request.dart';
import '../../models/sath_user.dart';
import '../../widgets/common.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/sath_cards.dart';
import 'meetup_detail_screen.dart';

/// Manage incoming/outgoing meetup requests and all accepted meetups.
///
/// Shown as the "Meetups" tab inside [MainShell] and also pushable as a route
/// (from notifications) when [asRoute] is true.
class MeetupsScreen extends StatefulWidget {
  const MeetupsScreen({
    super.key,
    required this.user,
    this.onOpenDiscover,
    this.asRoute = false,
  });

  final SathUser user;
  final VoidCallback? onOpenDiscover;
  final bool asRoute;

  @override
  State<MeetupsScreen> createState() => _MeetupsScreenState();
}

class _MeetupsScreenState extends State<MeetupsScreen> {
  int _tab = 0;
  Timer? _ticker;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _respond(MeetupRequest request, bool accept) async {
    if (_busy.contains(request.id)) return;
    setState(() => _busy.add(request.id));
    final repo = AppScope.of(context).repository;
    try {
      await repo.respondToRequest(request.id, accept: accept);
      if (!mounted) return;
      if (!accept) {
        showSathSnack(context, 'Request declined.');
        return;
      }
      final requests = await repo.watchRequests(widget.user.uid).first;
      MeetupRequest? updated;
      for (final item in requests) {
        if (item.id == request.id) {
          updated = item;
          break;
        }
      }
      final meetupId = updated?.meetupId;
      if (!mounted) return;
      if (meetupId == null) {
        showSathSnack(
          context,
          'Request accepted. Open the Meetups tab to see your new plan.',
        );
        return;
      }
      showSathSnack(context, 'Accepted! A private chat is ready for you two.');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              MeetupDetailScreen(user: widget.user, meetupId: meetupId),
        ),
      );
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(request.id));
    }
  }

  Future<void> _withdraw(MeetupRequest request) async {
    if (_busy.contains(request.id)) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Withdraw request?',
      message:
          '${request.toName} will no longer see your request to ${request.activityId == 'talk' ? 'talk' : 'meet up'}. You can send a new one later.',
      confirmLabel: 'Withdraw',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy.add(request.id));
    try {
      await AppScope.of(context).repository.cancelRequest(request.id);
      if (mounted) showSathSnack(context, 'Request withdrawn.');
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(request.id));
    }
  }

  void _openMeetup(String meetupId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MeetupDetailScreen(user: widget.user, meetupId: meetupId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = widget.asRoute ? 28.0 : 120.0;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  if (widget.asRoute) ...[
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Meetups',
                          style: TextStyle(
                            color: context.inkColor,
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.9,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Requests, plans and private meetup chats.',
                          style: TextStyle(
                            color: context.mutedColor,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.asRoute) NotificationBell(user: widget.user),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _TabSwitch(
                tab: _tab,
                onChanged: (value) => setState(() => _tab = value),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _tab == 0
                  ? _RequestsTab(
                      user: widget.user,
                      bottomPadding: bottomPadding,
                      busy: _busy,
                      onAccept: (request) => _respond(request, true),
                      onDecline: (request) => _respond(request, false),
                      onWithdraw: _withdraw,
                      onOpenMeetup: _openMeetup,
                      onOpenDiscover: widget.onOpenDiscover,
                    )
                  : _MeetupsTab(
                      user: widget.user,
                      bottomPadding: bottomPadding,
                      onOpenMeetup: _openMeetup,
                      onOpenDiscover: widget.onOpenDiscover,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabSwitch extends StatelessWidget {
  const _TabSwitch({required this.tab, required this.onChanged});

  final int tab;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.cardHighColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          _TabButton(
            label: 'Requests',
            icon: Icons.mark_email_unread_outlined,
            selected: tab == 0,
            onTap: () => onChanged(0),
          ),
          _TabButton(
            label: 'My meetups',
            icon: Icons.event_available_rounded,
            selected: tab == 1,
            onTap: () => onChanged(1),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? context.cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: context.isDark ? 0.2 : 0.06,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.primary : context.mutedColor,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? context.inkColor : context.mutedColor,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestsTab extends StatelessWidget {
  const _RequestsTab({
    required this.user,
    required this.bottomPadding,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onWithdraw,
    required this.onOpenMeetup,
    required this.onOpenDiscover,
  });

  final SathUser user;
  final double bottomPadding;
  final Set<String> busy;
  final ValueChanged<MeetupRequest> onAccept;
  final ValueChanged<MeetupRequest> onDecline;
  final ValueChanged<MeetupRequest> onWithdraw;
  final ValueChanged<String> onOpenMeetup;
  final VoidCallback? onOpenDiscover;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    final now = DateTime.now();
    return StreamBuilder<List<MeetupRequest>>(
      stream: repo.watchRequests(user.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SathLoader(label: 'Loading your requests…');
        }
        if (snapshot.hasError) {
          return ErrorState(message: snapshot.error.toString());
        }
        final all = snapshot.data ?? const <MeetupRequest>[];
        final incoming = <MeetupRequest>[];
        final outgoing = <MeetupRequest>[];
        final history = <MeetupRequest>[];
        for (final request in all) {
          final status = request.effectiveStatus(now);
          if (status == MeetupRequestStatus.pending) {
            if (request.isIncomingFor(user.uid)) {
              incoming.add(request);
            } else {
              outgoing.add(request);
            }
          } else {
            history.add(request);
          }
        }
        int newestFirst(MeetupRequest a, MeetupRequest b) =>
            b.createdAt.compareTo(a.createdAt);
        incoming.sort(newestFirst);
        outgoing.sort(newestFirst);
        history.sort(newestFirst);

        if (all.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPadding),
            children: [
              EmptyState(
                emoji: '📨',
                title: 'No meetup requests yet',
                message: 'When you ask someone to meet or someone asks you, it shows up here. Accepting a request creates a meetup and a private chat.',
                actionLabel: onOpenDiscover == null
                    ? null
                    : 'Find people nearby',
                onAction: onOpenDiscover,
              ),
            ],
          );
        }

        Widget card(MeetupRequest request) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RequestCard(
            request: request,
            uid: user.uid,
            busy: busy.contains(request.id),
            onAccept: () => onAccept(request),
            onDecline: () => onDecline(request),
            onWithdraw: () => onWithdraw(request),
            onOpenMeetup: request.meetupId == null
                ? null
                : () => onOpenMeetup(request.meetupId!),
          ),
        );

        return ListView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, bottomPadding),
          children: [
            if (incoming.isNotEmpty) ...[
              _GroupHeader(
                title: 'Needs your reply',
                count: incoming.length,
                color: AppColors.amber,
              ),
              ...incoming.map(card),
              const SizedBox(height: 8),
            ],
            if (outgoing.isNotEmpty) ...[
              _GroupHeader(
                title: 'Sent by you',
                count: outgoing.length,
                color: AppColors.electricBlue,
              ),
              ...outgoing.map(card),
              const SizedBox(height: 8),
            ],
            if (history.isNotEmpty) ...[
              _GroupHeader(
                title: 'Past requests',
                count: history.length,
                color: context.mutedColor,
              ),
              ...history.map(card),
            ],
            const SizedBox(height: 6),
            Text(
              'Pending requests expire automatically after 30 minutes. Declined or expired requests can be sent again later.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 10.3,
                height: 1.4,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MeetupsTab extends StatelessWidget {
  const _MeetupsTab({
    required this.user,
    required this.bottomPadding,
    required this.onOpenMeetup,
    required this.onOpenDiscover,
  });

  final SathUser user;
  final double bottomPadding;
  final ValueChanged<String> onOpenMeetup;
  final VoidCallback? onOpenDiscover;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return StreamBuilder<List<Meetup>>(
      stream: repo.watchMeetups(user.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SathLoader(label: 'Loading your meetups…');
        }
        if (snapshot.hasError) {
          return ErrorState(message: snapshot.error.toString());
        }
        final all = snapshot.data ?? const <Meetup>[];
        final active = all.where((meetup) => meetup.isActive).toList()
          ..sort((a, b) => a.agreedTime.compareTo(b.agreedTime));
        final past = all.where((meetup) => !meetup.isActive).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

        if (all.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPadding),
            children: [
              EmptyState(
                emoji: '🤝',
                title: 'No meetups yet',
                message: 'Accept a request or send one yourself. Once someone accepts, your meetup and private chat appear here.',
                actionLabel: onOpenDiscover == null
                    ? null
                    : 'Find people nearby',
                onAction: onOpenDiscover,
              ),
            ],
          );
        }

        return ListView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, bottomPadding),
          children: [
            if (active.isNotEmpty) ...[
              _GroupHeader(
                title: 'Active meetups',
                count: active.length,
                color: AppColors.success,
              ),
              ...active.map(
                (meetup) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MeetupCard(
                    meetup: meetup,
                    uid: user.uid,
                    onTap: () => onOpenMeetup(meetup.id),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (past.isNotEmpty) ...[
              _GroupHeader(
                title: 'Past meetups',
                count: past.length,
                color: context.mutedColor,
              ),
              ...past.map(
                (meetup) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MeetupCard(
                    meetup: meetup,
                    uid: user.uid,
                    onTap: () => onOpenMeetup(meetup.id),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Open a meetup to confirm plans, chat privately or opt in to temporary precise location sharing.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 10.3,
                height: 1.4,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9, top: 4),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            title,
            style: TextStyle(
              color: context.inkColor,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
