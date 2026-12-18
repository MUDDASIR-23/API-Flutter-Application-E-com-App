import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/gradient_button.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.emoji,
    required this.title,
    required this.body,
    required this.accent,
  });

  final String emoji;
  final String title;
  final String body;
  final Color accent;
}

const List<_OnboardingPage> _pages = [
  _OnboardingPage(
    emoji: '⚡',
    title: 'Find someone\nfor right now',
    body: 'Going for chai, the gym or a walk? Tap I\'m Available Now and connect with people who are free in the next 15, 30 or 60 minutes.',
    accent: AppColors.mint,
  ),
  _OnboardingPage(
    emoji: '✨',
    title: 'From chai to\ngaming',
    body: 'Twelve everyday activities — chai, coffee, lunch, dinner, walks, gym, gaming, study, shopping, hangouts, real talk and more. Post a plan or join one.',
    accent: AppColors.primary,
  ),
  _OnboardingPage(
    emoji: '🛡️',
    title: 'Meet safely,\non your terms',
    body: 'Only an approximate area is shown by default. Precise location stays private unless you both explicitly opt in for a short meetup window. Block and report anytime.',
    accent: AppColors.electricBlue,
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await AppScope.of(context).settings.markOnboardingSeen();
  }

  void _next() {
    if (_page >= _pages.length - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.darkHeroGradient),
        child: Stack(
          children: [
            Positioned(
              top: -120,
              right: -100,
              child: _Glow(
                color: _pages[_page].accent.withValues(alpha: 0.35),
                size: 340,
              ),
            ),
            Positioned(
              bottom: 160,
              left: -140,
              child: _Glow(
                color: AppColors.electricBlue.withValues(alpha: 0.22),
                size: 320,
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 14, 0),
                    child: Row(
                      children: [
                        const BrandMark(size: 38, showShadow: false),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Alongside',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (index) => setState(() => _page = index),
                      itemBuilder: (context, index) =>
                          _PageContent(page: _pages[index], index: index),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_pages.length, (index) {
                            final active = index == _page;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: active ? 28 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: active
                                    ? _pages[_page].accent
                                    : Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 24),
                        GradientButton(
                          label: isLast ? 'Get started' : 'Next',
                          icon: isLast
                              ? Icons.rocket_launch_rounded
                              : Icons.arrow_forward_rounded,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              _pages[_page].accent,
                              _pages[_page].accent.withValues(alpha: 0.72),
                            ],
                          ),
                          loading: _finishing,
                          onPressed: _next,
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                          ),
                          child: const Text(
                            'I already have an account',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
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

class _PageContent extends StatelessWidget {
  const _PageContent({required this.page, required this.index});

  final _OnboardingPage page;
  final int index;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Scrolls on short screens / large text scales instead of overflowing.
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 28).clamp(0.0, 100000.0),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                _Illustration(page: page, index: index),
                const SizedBox(height: 34),
                Text(
                  page.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                    letterSpacing: -1.2,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  page.body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.68),
                    fontSize: 14,
                    height: 1.55,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.page, required this.index});

  final _OnboardingPage page;
  final int index;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      height: 260,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  page.accent.withValues(alpha: 0.42),
                  page.accent.withValues(alpha: 0.06),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(48),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    page.accent.withValues(alpha: 0.95),
                    page.accent.withValues(alpha: 0.55),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: page.accent.withValues(alpha: 0.35),
                    blurRadius: 50,
                    offset: const Offset(0, 22),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  page.emoji,
                  style: const TextStyle(fontSize: 72, height: 1),
                ),
              ),
            ),
          ),
          if (index == 0) ...[
            const Positioned(
              top: 6,
              right: 4,
              child: _FloatCard(
                icon: Icons.bolt_rounded,
                color: AppColors.mint,
                label: '30 min',
                angle: 0.06,
              ),
            ),
            const Positioned(
              bottom: 10,
              left: 0,
              child: _FloatCard(
                icon: Icons.people_alt_rounded,
                color: AppColors.electricBlue,
                label: 'Nearby & free',
                angle: -0.05,
              ),
            ),
          ],
          if (index == 1)
            Positioned(
              bottom: 2,
              left: 0,
              right: 0,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: ActivityCatalog.all.take(7).map((activity) {
                  return Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        activity.emoji,
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          if (index == 2) ...[
            const Positioned(
              top: 10,
              right: 6,
              child: _FloatCard(
                icon: Icons.shield_rounded,
                color: AppColors.mint,
                label: 'Public by default',
                angle: 0.05,
              ),
            ),
            const Positioned(
              bottom: 12,
              left: 0,
              child: _FloatCard(
                icon: Icons.location_off_rounded,
                color: AppColors.electricBlue,
                label: 'Exact GPS off',
                angle: -0.05,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FloatCard extends StatelessWidget {
  const _FloatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.angle,
  });

  final IconData icon;
  final Color color;
  final String label;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF182036).withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 14, color: color),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(size: Size.square(size), painter: _GlowPainter(color)),
    );
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: size.width / 2));
    canvas.drawCircle(center, math.max(size.width, size.height) / 2, paint);
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) =>
      oldDelegate.color != color;
}
