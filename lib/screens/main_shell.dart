import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_scope.dart';
import '../core/app_theme.dart';
import '../models/meetup_request.dart';
import '../models/sath_user.dart';
import '../widgets/common.dart';
import '../widgets/sheets/availability_sheet.dart';
import '../screens/create/create_activity_screen.dart';
import '../screens/discover/discover_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/meetups/meetups_screen.dart';
import '../screens/profile/profile_screen.dart';

enum _CreateAction { availability, plan, discover }

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.user});

  final SathUser user;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  late List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _buildPages();
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.user, widget.user)) {
      _buildPages();
    }
  }

  void _buildPages() {
    _pages = [
      HomeScreen(
        user: widget.user,
        onOpenDiscover: () => _select(1),
        onOpenMeetups: () => _select(2),
        onOpenProfile: () => _select(3),
      ),
      DiscoverScreen(user: widget.user),
      MeetupsScreen(user: widget.user),
      ProfileScreen(user: widget.user),
    ];
  }

  void _select(int index) {
    if (_index == index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = index);
  }

  Future<void> _openCreateMenu() async {
    HapticFeedback.mediumImpact();
    final action = await showModalBottomSheet<_CreateAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => _CreateMenuSheet(),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _CreateAction.availability:
        final result = await showAvailabilitySheet(context, user: widget.user);
        if (result != null && mounted) {
          showSathSnack(
            context,
            'You\'re live for ${result.durationMinutes} minutes. People nearby can now ask to join.',
          );
        }
        break;
      case _CreateAction.plan:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CreateActivityScreen(user: widget.user),
          ),
        );
        break;
      case _CreateAction.discover:
        _select(1);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: _SathNavBar(
        index: _index,
        uid: widget.user.uid,
        onSelect: _select,
        onCreate: _openCreateMenu,
      ),
    );
  }
}

class _CreateMenuSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'What\'s the move?',
            style: TextStyle(
              color: context.inkColor,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Go live for a short window, or post a plan for later.',
            style: TextStyle(color: context.mutedColor, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          _CreateOption(
            icon: Icons.bolt_rounded,
            title: 'I\'m Available Now',
            subtitle: 'Pick an activity and a 15, 30 or 60 minute window.',
            gradient: AppColors.mintGradient,
            onTap: () => Navigator.of(context).pop(_CreateAction.availability),
          ),
          const SizedBox(height: 10),
          _CreateOption(
            icon: Icons.add_circle_outline_rounded,
            title: 'Post a plan',
            subtitle: 'Choose a time, place and how many people you need.',
            gradient: AppColors.brandGradient,
            onTap: () => Navigator.of(context).pop(_CreateAction.plan),
          ),
          const SizedBox(height: 10),
          _CreateOption(
            icon: Icons.explore_rounded,
            title: 'Browse people nearby',
            subtitle: 'See who\'s free right now and send a meetup request.',
            gradient: const LinearGradient(
              colors: [AppColors.sky, AppColors.electricBlue],
            ),
            onTap: () => Navigator.of(context).pop(_CreateAction.discover),
          ),
          const SizedBox(height: 10),
          Text(
            'Alongside only shares your approximate area. Exact GPS stays off unless you both explicitly opt in during an active meetup.',
            style: TextStyle(
              color: context.mutedColor,
              fontSize: 10.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateOption extends StatelessWidget {
  const _CreateOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: Colors.white, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: context.inkColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 10.8,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.mutedColor,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SathNavBar extends StatelessWidget {
  const _SathNavBar({
    required this.index,
    required this.uid,
    required this.onSelect,
    required this.onCreate,
  });

  final int index;
  final String uid;
  final ValueChanged<int> onSelect;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repository;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Container(
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: context.isDark
                ? AppColors.darkSurface.withValues(alpha: 0.98)
                : Colors.white.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: context.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: context.isDark ? 0.35 : 0.08,
                ),
                blurRadius: 26,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              _NavItem(
                icon: Icons.home_rounded,
                outlinedIcon: Icons.home_outlined,
                label: 'Home',
                active: index == 0,
                onTap: () => onSelect(0),
              ),
              _NavItem(
                icon: Icons.explore_rounded,
                outlinedIcon: Icons.explore_outlined,
                label: 'Discover',
                active: index == 1,
                onTap: () => onSelect(1),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: onCreate,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: AppColors.brandGradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.4),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Create',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              StreamBuilder<List<MeetupRequest>>(
                stream: repo.watchRequests(uid),
                builder: (context, snapshot) {
                  final pending = (snapshot.data ?? const <MeetupRequest>[])
                      .where(
                        (request) =>
                            request.isIncomingFor(uid) &&
                            request.effectiveStatus(DateTime.now()) ==
                                MeetupRequestStatus.pending,
                      )
                      .length;
                  return _NavItem(
                    icon: Icons.event_available_rounded,
                    outlinedIcon: Icons.event_note_outlined,
                    label: 'Meetups',
                    active: index == 2,
                    badge: pending,
                    onTap: () => onSelect(2),
                  );
                },
              ),
              _NavItem(
                icon: Icons.person_rounded,
                outlinedIcon: Icons.person_outline_rounded,
                label: 'Profile',
                active: index == 3,
                onTap: () => onSelect(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.outlinedIcon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final IconData outlinedIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : context.mutedColor;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 42,
              height: 28,
              decoration: BoxDecoration(
                color: active
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(active ? icon : outlinedIcon, size: 21, color: color),
                  if (badge > 0)
                    Positioned(
                      top: 1,
                      right: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(minWidth: 14),
                        decoration: BoxDecoration(
                          color: AppColors.rose,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge > 9 ? '9+' : '$badge',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
