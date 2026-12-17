import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photoUrl = '',
    this.size = 52,
    this.online = false,
    this.borderWidth = 2,
    this.heroTag,
  });

  final String name;
  final String photoUrl;
  final double size;
  final bool online;
  final double borderWidth;
  final Object? heroTag;

  static const List<List<Color>> _gradients = [
    [Color(0xFF8B6BFF), Color(0xFF5B3DF5)],
    [Color(0xFF38BDF8), Color(0xFF2563EB)],
    [Color(0xFFFFB86B), Color(0xFFF07B3F)],
    [Color(0xFF34E3B5), Color(0xFF0E9F6E)],
    [Color(0xFFFF8AA5), Color(0xFFDB2777)],
    [Color(0xFFA78BFA), Color(0xFF7C3AED)],
  ];

  List<Color> get _gradient {
    final seed = name.runes.fold<int>(0, (sum, rune) => sum + rune);
    return _gradients[seed % _gradients.length];
  }

  Widget _photo() {
    if (photoUrl.startsWith('data:image')) {
      try {
        final comma = photoUrl.indexOf(',');
        if (comma == -1) return const SizedBox.shrink();
        final bytes = base64Decode(photoUrl.substring(comma + 1));
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: size,
          height: size,
          errorBuilder: (_, _, _) => _fallback(),
        );
      } catch (_) {
        return _fallback();
      }
    }
    if (photoUrl.startsWith('http')) {
      return Image.network(
        photoUrl,
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    final colors = _gradient;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: Text(
          SathFormat.initials(name),
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.34,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: context.isDark ? AppColors.darkBorder : Colors.white,
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.25 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipOval(child: SizedBox.expand(child: _photo())),
    );

    final child = Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (online)
          Positioned(
            right: 1,
            bottom: 2,
            child: Container(
              width: size * 0.24,
              height: size * 0.24,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
                border: Border.all(
                  color: context.isDark ? AppColors.darkSurface : Colors.white,
                  width: 2,
                ),
              ),
            ),
          ),
      ],
    );

    if (heroTag != null) {
      return Hero(tag: heroTag!, child: child);
    }
    return child;
  }
}
