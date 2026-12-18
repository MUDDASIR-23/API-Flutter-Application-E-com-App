import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../data/sath_repository.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/common.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/user_avatar.dart';
import '../safety/community_guidelines_screen.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  String? _busy;

  Future<void> _run(String key, Future<void> Function() action) async {
    if (_busy != null) return;
    setState(() => _busy = key);
    try {
      await action();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (mounted) {
        showSathSnack(context, error.toString(), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _demoSignIn(DemoAccountInfo account) async {
    final repo = AppScope.of(context).repository;
    await _run('demo_${account.uid}', () async {
      await repo.signIn(email: account.email, password: account.password);
    });
  }

  Future<void> _googleSignIn() async {
    final repo = AppScope.of(context).repository;
    await _run('google', () => repo.signInWithGoogle());
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final repo = scope.repository;
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.darkHeroGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 26),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 44,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const BrandMark(size: 42, showShadow: false),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Alongside',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          if (repo.isDemo) ...[
                            const SizedBox(width: 8),
                            const DemoBadge(),
                          ],
                        ],
                      ),
                      const SizedBox(height: 42),
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            Color(0xFFB8A6FF),
                            Color(0xFF8B6BFF),
                            Color(0xFF5BC8FF),
                          ],
                        ).createShader(bounds),
                        child: const Text(
                          "Don't do it\nalone.",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w900,
                            height: 1.02,
                            letterSpacing: -1.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Find someone nearby to grab chai, hit the gym, study or simply talk — right when you\'re free.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 14.5,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: const [
                          _FactChip(emoji: '✨', label: '12 activities'),
                          SizedBox(width: 8),
                          _FactChip(emoji: '⚡', label: '15–60 min'),
                          SizedBox(width: 8),
                          _FactChip(emoji: '🔒', label: '18+ only'),
                        ],
                      ),
                      const SizedBox(height: 34),
                      GradientButton(
                        label: 'Create account',
                        icon: Icons.person_add_alt_1_rounded,
                        onPressed: _busy != null
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SignupScreen(),
                                ),
                              ),
                      ),
                      const SizedBox(height: 12),
                      _GlassButton(
                        label: 'I already have an account',
                        icon: Icons.login_rounded,
                        onPressed: _busy != null
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const LoginScreen(),
                                ),
                              ),
                      ),
                      if (repo.supportsGoogleSignIn) ...[
                        const SizedBox(height: 12),
                        _GlassButton(
                          label: _busy == 'google'
                              ? 'Connecting to Google…'
                              : 'Continue with Google',
                          icon: Icons.g_mobiledata_rounded,
                          onPressed: _busy != null ? null : _googleSignIn,
                        ),
                      ],
                      if (repo.isDemo) ...[
                        const SizedBox(height: 26),
                        _DemoPanel(busy: _busy, onSelect: _demoSignIn),
                      ],
                      const SizedBox(height: 26),
                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'By continuing you confirm you\'re 18 or older.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 10.8,
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const CommunityGuidelinesScreen(),
                                ),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white70,
                                minimumSize: const Size(0, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Community Guidelines',
                                style: TextStyle(fontSize: 10.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.emoji, required this.label});

  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.55 : 1,
      child: Material(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onPressed,
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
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

class _DemoPanel extends StatelessWidget {
  const _DemoPanel({required this.busy, required this.onSelect});

  final String? busy;
  final ValueChanged<DemoAccountInfo> onSelect;

  @override
  Widget build(BuildContext context) {
    final accounts = AppScope.of(context).repository.demoAccounts;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.science_outlined,
                  color: AppColors.amber,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Preview mode · local demo data',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Firebase isn\'t connected in this build, so Alongside is running on local sample data. Every action is real and saved on this device — nothing is uploaded, and these fictional people never appear in production.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.62),
              fontSize: 11,
              height: 1.45,
            ),
          ),
          if (accounts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'Tap a demo account to explore',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ...accounts.map((account) {
              final loading = busy == 'demo_${account.uid}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: busy == null ? () => onSelect(account) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          UserAvatar(
                            name: account.name,
                            size: 40,
                            borderWidth: 1.5,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${account.name}, ${account.age}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  account.headline,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.55),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (loading)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.amber,
                              ),
                            )
                          else
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            Text(
              'Or log in with any demo email (e.g. ahmed@alongside.demo) and password demo1234.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 10,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
