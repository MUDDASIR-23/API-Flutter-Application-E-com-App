import 'package:intl/intl.dart';

/// Human friendly formatting helpers used across the app.
class SathFormat {
  SathFormat._();

  static String greeting(DateTime now) {
    final hour = now.hour;
    if (hour < 5) return 'Up late';
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String clock(DateTime time) => DateFormat.jm().format(time.toLocal());

  static String shortDate(DateTime time) {
    final local = time.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    if (diff > 1 && diff < 7) return DateFormat.EEEE().format(local);
    return DateFormat('d MMM').format(local);
  }

  static String meetupTime(DateTime time, {DateTime? now}) {
    return '${shortDate(time)} · ${clock(time)}';
  }

  static String relative(DateTime time, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(time);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('d MMM').format(time.toLocal());
  }

  static String messageTime(DateTime time) =>
      DateFormat.jm().format(time.toLocal());

  static String countdown(Duration remaining) {
    if (remaining.isNegative) return '00:00';
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  static String remainingLabel(DateTime expiresAt, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = expiresAt.difference(current);
    if (diff.isNegative || diff.inSeconds <= 0) return 'Expired';
    if (diff.inMinutes < 1) return 'Less than a minute left';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min left';
    final hours = diff.inHours;
    final mins = diff.inMinutes % 60;
    return mins == 0 ? '${hours}h left' : '${hours}h ${mins}m left';
  }

  static String approxDistance(double? km) {
    if (km == null) return 'Distance hidden';
    if (km < 0.5) return 'Under 500 m away';
    if (km < 10) return 'Approx. ${km.toStringAsFixed(1)} km away';
    return 'Approx. ${km.round()} km away';
  }

  static String shortDistance(double? km) {
    if (km == null) return 'Nearby';
    if (km < 0.5) return '< 0.5 km';
    if (km < 10) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  static String planWhen(DateTime startsAt, {DateTime? now}) {
    final current = now ?? DateTime.now();
    if (startsAt.difference(current).inMinutes.abs() <= 2) {
      return 'Right now';
    }
    return meetupTime(startsAt, now: current);
  }
}

extension _StringCharacters on String {
  Iterable<String> get characters sync* {
    for (final rune in runes) {
      yield String.fromCharCode(rune);
    }
  }
}
