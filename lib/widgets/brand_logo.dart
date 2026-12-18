import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64, this.showShadow = true});

  final double size;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  blurRadius: size * 0.45,
                  offset: Offset(0, size * 0.18),
                ),
              ]
            : null,
      ),
      child: Center(
        child: SizedBox(
          width: size * 0.56,
          height: size * 0.56,
          child: CustomPaint(painter: _SathMarkPainter()),
        ),
      ),
    );
  }
}

class _SathMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.11;
    final soft = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final left = Rect.fromCircle(
      center: Offset(size.width * 0.34, size.height * 0.5),
      radius: size.width * 0.28,
    );
    final right = Rect.fromCircle(
      center: Offset(size.width * 0.66, size.height * 0.5),
      radius: size.width * 0.28,
    );
    canvas.drawOval(left, soft);
    canvas.drawOval(
      right,
      Paint()..color = Colors.white.withValues(alpha: 0.3),
    );
    canvas.drawOval(left, stroke);
    canvas.drawOval(right, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.size = 64,
    this.showTagline = true,
    this.light = false,
  });

  final double size;
  final bool showTagline;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final textColor = light ? Colors.white : context.inkColor;
    final muted = light ? Colors.white70 : context.mutedColor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: size),
        const SizedBox(height: 18),
        Text(
          'Alongside',
          style: TextStyle(
            color: textColor,
            fontSize: size * 0.46,
            fontWeight: FontWeight.w900,
            letterSpacing: size * 0.012,
            height: 1,
          ),
        ),
        if (showTagline) ...[
          const SizedBox(height: 8),
          Text(
            "Don't Do It Alone.",
            style: TextStyle(
              color: muted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ],
    );
  }
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.amber,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'DEMO MODE',
            style: TextStyle(
              color: AppColors.amber,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}
