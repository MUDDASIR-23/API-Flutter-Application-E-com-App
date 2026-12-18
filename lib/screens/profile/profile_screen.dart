import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../models/sath_user.dart';
import '../../widgets/activity_art.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/common.dart';
import '../../widgets/user_avatar.dart';
import '../notifications/notifications_screen.dart';
import '../safety/community_guidelines_screen.dart';
import '../safety/safety_center_screen.dart';
import 'blocked_users_screen.dart';
import 'edit_profile_screen.dart';
import 'my_posts_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user});

  final SathUser user;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _busy;

  Future<void> _logout() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You can sign back in any time. Your plans and chats stay safe.',
      confirmLabel: 'Log out',
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = 'logout');
    try {
      await AppScope.of(context).repository.signOut();
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _deleteAccount() async {
    final repo = AppScope.of(context).repository;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteAccountDialog(showPassword: !repo.isDemo),
    );
    if (password == null || !mounted) return;
    setState(() => _busy = 'delete');
    try {
      await repo.deleteAccount(
        password: password.trim().isEmpty ? null : password.trim(),
      );
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _resetDemo() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Reset demo data?',
      message: 'This clears the local demo accounts, plans, requests and chats on this device, then reseeds the original sample data. You\'ll be signed out. Nothing in Firebase is touched.',
      confirmLabel: 'Reset demo',
      destructive: true,
      icon: Icons.restart_alt_rounded,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = 'reset');
    try {
      await AppScope.of(context).repository.resetDemoData();
    } catch (error) {
      if (mounted) showSathSnack(context, error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final repo = scope.repository;
    final settings = scope.settings;
    final user = widget.user;
    final busy = _busy != null;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Profile',
                    style: TextStyle(
                      color: context.inkColor,
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.9,
                    ),
                  ),
                ),
                if (repo.isDemo) const DemoBadge(),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -40,
                    top: -50,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          UserAvatar(
                            name: user.fullName,
                            photoUrl: user.photoUrl,
                            size: 70,
                            borderWidth: 2.5,
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.age > 0
                                      ? '${user.fullName}, ${user.age}'
                                      : user.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.place_outlined,
                                      size: 12,
                                      color: Colors.white70,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        user.locationLabel.isEmpty
                                            ? 'Add your area'
                                            : user.locationLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.82,
                                          ),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Member since ${DateFormat('MMM yyyy').format(user.createdAt)}',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 9.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (user.bio.trim().isNotEmpty) ...[
                        const SizedBox(height: 13),
                        Text(
                          user.bio,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 11.8,
                            height: 1.45,
                          ),
                        ),
                      ],
                      const SizedBox(height: 13),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...user.activityIds
                              .take(4)
                              .map(
                                (id) => ActivityPill(
                                  activityId: id,
                                  compact: true,
                                  showAdultBadge: true,
                                ),
                              ),
                          if (user.activityIds.length > 4)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Text(
                                '+${user.activityIds.length - 4}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: busy
                              ? null
                              : () => _push(EditProfileScreen(user: user)),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primaryDeep,
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          icon: const Icon(Icons.edit_rounded, size: 16),
                          label: const Text('Edit profile'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    icon: Icons.interests_rounded,
                    value: '${user.activityIds.length}',
                    label: 'interests',
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    icon: Icons.translate_rounded,
                    value: '${user.languages.length}',
                    label: 'languages',
                    color: AppColors.electricBlue,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    icon: Icons.bolt_rounded,
                    value: user.availabilityPrefs.isEmpty
                        ? 'Flexible'
                        : '${user.availabilityPrefs.length}',
                    label: user.availabilityPrefs.isEmpty
                        ? 'availability'
                        : 'time slots',
                    color: AppColors.mint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const _SectionTitle('Your activity'),
            _ProfileTile(
              icon: Icons.event_note_rounded,
              color: AppColors.primary,
              title: 'My plans',
              subtitle: 'Plans you posted, live or expired',
              onTap: () => _push(MyPostsScreen(user: user)),
            ),
            _ProfileTile(
              icon: Icons.notifications_none_rounded,
              color: AppColors.electricBlue,
              title: 'Notifications',
              subtitle: 'Requests, messages and reminders',
              onTap: () => _push(NotificationsScreen(user: user)),
            ),
            const SizedBox(height: 18),
            const _SectionTitle('Safety & privacy'),
            _ProfileTile(
              icon: Icons.shield_outlined,
              color: AppColors.success,
              title: 'Safety Center',
              subtitle: 'Meeting safely, location privacy, emergencies',
              onTap: () => _push(SafetyCenterScreen(user: user)),
            ),
            _ProfileTile(
              icon: Icons.block_rounded,
              color: AppColors.coral,
              title: 'Blocked users',
              subtitle: 'Manage who can\'t contact you',
              onTap: () => _push(BlockedUsersScreen(user: user)),
            ),
            _ProfileTile(
              icon: Icons.menu_book_rounded,
              color: AppColors.amber,
              title: 'Community Guidelines',
              subtitle: 'The rules that keep Alongside safe',
              onTap: () => _push(const CommunityGuidelinesScreen()),
            ),
            const SizedBox(height: 18),
            const _SectionTitle('Appearance'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Theme',
                    style: TextStyle(
                      color: context.inkColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      _ThemeChoice(
                        label: 'System',
                        icon: Icons.brightness_auto_rounded,
                        selected: settings.themeMode == ThemeMode.system,
                        onTap: () => settings.setThemeMode(ThemeMode.system),
                      ),
                      const SizedBox(width: 7),
                      _ThemeChoice(
                        label: 'Light',
                        icon: Icons.light_mode_rounded,
                        selected: settings.themeMode == ThemeMode.light,
                        onTap: () => settings.setThemeMode(ThemeMode.light),
                      ),
                      const SizedBox(width: 7),
                      _ThemeChoice(
                        label: 'Dark',
                        icon: Icons.dark_mode_rounded,
                        selected: settings.themeMode == ThemeMode.dark,
                        onTap: () => settings.setThemeMode(ThemeMode.dark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (repo.isDemo) ...[
              const SizedBox(height: 18),
              const _SectionTitle('Demo Mode'),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.science_outlined,
                          size: 18,
                          color: AppColors.amber,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Local preview data',
                            style: TextStyle(
                              color: context.inkColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'This build isn\'t connected to Firebase. Everything you do is stored on this device only. The demo people are fictional and never appear in production.',
                      style: TextStyle(
                        color: context.mutedColor,
                        fontSize: 10.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: busy ? null : _resetDemo,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          foregroundColor: AppColors.amber,
                          side: BorderSide(
                            color: AppColors.amber.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.restart_alt_rounded, size: 17),
                        label: Text(
                          _busy == 'reset' ? 'Resetting…' : 'Reset demo data',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            const _SectionTitle('Account'),
            _ProfileTile(
              icon: Icons.logout_rounded,
              color: context.mutedColor,
              title: _busy == 'logout' ? 'Logging out…' : 'Log out',
              subtitle: 'Sign out of this device',
              onTap: busy ? null : _logout,
            ),
            _ProfileTile(
              icon: Icons.delete_forever_rounded,
              color: AppColors.danger,
              title: _busy == 'delete' ? 'Deleting…' : 'Delete account',
              subtitle: 'Permanently remove your profile and data',
              danger: true,
              onTap: busy ? null : _deleteAccount,
            ),
            const SizedBox(height: 22),
            Center(
              child: Column(
                children: [
                  Text(
                    'Alongside · Don\'t Do It Alone.',
                    style: TextStyle(
                      color: context.mutedColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Adults 18+ only. Version 1.0.0',
                    style: TextStyle(color: context.mutedColor, fontSize: 9.8),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        label,
        style: TextStyle(
          color: context.inkColor,
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: danger
                    ? AppColors.danger.withValues(alpha: 0.18)
                    : context.borderColor,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 19, color: color),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: danger ? AppColors.danger : context.inkColor,
                          fontSize: 12.8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 10.3,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: context.mutedColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.inkColor,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.mutedColor, fontSize: 8.8),
          ),
        ],
      ),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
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
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.12)
                : context.cardHighColor,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? AppColors.primary : context.borderColor,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? AppColors.primary : context.mutedColor,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.primary : context.mutedColor,
                  fontSize: 10.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.showPassword});

  final bool showPassword;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _passwordController = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(
        Icons.delete_forever_rounded,
        color: AppColors.danger,
        size: 30,
      ),
      title: const Text('Delete account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently removes your Alongside profile, availability, plans, requests, meetups, chats and notifications. It cannot be undone.',
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            if (widget.showPassword) ...[
              const SizedBox(height: 14),
              Text(
                'For email/password accounts, enter your current password to confirm. Google Sign-In accounts can leave this blank.',
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Current password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep my account'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(_passwordController.text),
          child: const Text('Delete forever'),
        ),
      ],
    );
  }
}
