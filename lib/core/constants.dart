import 'package:flutter/material.dart';

/// A single activity category shown across Alongside.
///
/// The catalogue is intentionally data-driven so more activities can be added
/// later (or loaded from Firestore in a future release) without touching the UI.
class ActivityInfo {
  const ActivityInfo({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.emoji,
    required this.tagline,
    required this.colors,
    this.adultOnly = false,
    this.smokeFreeAlternativeId,
  });

  final String id;
  final String title;
  final String shortTitle;
  final String emoji;
  final String tagline;
  final List<Color> colors;
  final bool adultOnly;

  /// Optional safer/healthier activity suggested alongside adult-only options.
  final String? smokeFreeAlternativeId;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
  );
}

class ActivityCatalog {
  ActivityCatalog._();

  static const List<ActivityInfo> all = [
    ActivityInfo(
      id: 'smoke',
      title: 'Smoke Together',
      shortTitle: 'Smoke',
      emoji: '💨',
      tagline: 'A breather, together.',
      colors: [Color(0xFF64748B), Color(0xFF334155)],
      adultOnly: true,
      smokeFreeAlternativeId: 'chai',
    ),
    ActivityInfo(
      id: 'chai',
      title: 'Chai Together',
      shortTitle: 'Chai',
      emoji: '🫖',
      tagline: 'Cutting chai hits different with company.',
      colors: [Color(0xFFFFB86B), Color(0xFFF07B3F)],
    ),
    ActivityInfo(
      id: 'coffee',
      title: 'Coffee Together',
      shortTitle: 'Coffee',
      emoji: '☕',
      tagline: 'Good brew, better conversation.',
      colors: [Color(0xFFC08457), Color(0xFF7C4A2D)],
    ),
    ActivityInfo(
      id: 'lunch',
      title: 'Lunch Together',
      shortTitle: 'Lunch',
      emoji: '🍱',
      tagline: 'Sharing a table beats eating alone.',
      colors: [Color(0xFFFF8A65), Color(0xFFE64A19)],
    ),
    ActivityInfo(
      id: 'dinner',
      title: 'Dinner Together',
      shortTitle: 'Dinner',
      emoji: '🍽️',
      tagline: 'Make an evening of it.',
      colors: [Color(0xFF9C6ADE), Color(0xFF5B3DF5)],
    ),
    ActivityInfo(
      id: 'walk',
      title: 'Walk Together',
      shortTitle: 'Walk',
      emoji: '🚶',
      tagline: 'Steps feel lighter with someone beside you.',
      colors: [Color(0xFF34D399), Color(0xFF0E9F6E)],
    ),
    ActivityInfo(
      id: 'gym',
      title: 'Gym Together',
      shortTitle: 'Gym',
      emoji: '🏋️',
      tagline: 'Accountability partners welcome.',
      colors: [Color(0xFF60A5FA), Color(0xFF2563EB)],
    ),
    ActivityInfo(
      id: 'gaming',
      title: 'Gaming Together',
      shortTitle: 'Gaming',
      emoji: '🎮',
      tagline: 'Co-op, arcade or a friendly match.',
      colors: [Color(0xFFA78BFA), Color(0xFF7C3AED)],
    ),
    ActivityInfo(
      id: 'study',
      title: 'Study Together',
      shortTitle: 'Study',
      emoji: '📚',
      tagline: 'Quiet company, sharper focus.',
      colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
    ),
    ActivityInfo(
      id: 'shopping',
      title: 'Shopping Together',
      shortTitle: 'Shopping',
      emoji: '🛍️',
      tagline: 'Second opinions make every haul better.',
      colors: [Color(0xFFF472B6), Color(0xFFDB2777)],
    ),
    ActivityInfo(
      id: 'hangout',
      title: 'Hangout Together',
      shortTitle: 'Hangout',
      emoji: '✨',
      tagline: 'No plan? That is the plan.',
      colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
    ),
    ActivityInfo(
      id: 'talk',
      title: 'Just Talk',
      shortTitle: 'Talk',
      emoji: '💬',
      tagline: 'Sometimes you just need someone to listen.',
      colors: [Color(0xFF2DD4BF), Color(0xFF0D9488)],
    ),
  ];

  static ActivityInfo byId(String? id) {
    return all.firstWhere(
      (activity) => activity.id == id,
      orElse: () => all.firstWhere((activity) => activity.id == 'hangout'),
    );
  }

  static ActivityInfo? maybeById(String? id) {
    for (final activity in all) {
      if (activity.id == id) return activity;
    }
    return null;
  }
}

const List<String> kLanguages = [
  'English',
  'Urdu',
  'Hindi',
  'Punjabi',
  'Pashto',
  'Sindhi',
  'Balochi',
  'Arabic',
  'Bengali',
  'Tamil',
  'Spanish',
  'French',
  'German',
  'Turkish',
  'Chinese',
];

const List<String> kAvailabilityPreferences = [
  'Flexible / Anytime',
  'Weekday mornings',
  'Weekday afternoons',
  'Weekday evenings',
  'Weekend mornings',
  'Weekend evenings',
  'Late nights',
];

const List<String> kGenderOptions = [
  'Woman',
  'Man',
  'Non-binary',
  'Prefer not to say',
];

const List<int> kAvailabilityDurations = [15, 30, 60];
const List<int> kMeetupDurations = [15, 30, 45, 60, 90, 120];
const List<int> kPeopleNeededOptions = [1, 2, 3];

const List<String> kReportReasons = [
  'Harassment or bullying',
  'Spam or scam',
  'Fake profile',
  'Inappropriate messages',
  'Safety concern',
  'Under 18 user',
  'Other',
];

const List<String> kPublicPlaceTips = [
  'Meet in a busy, well-lit public place — a café, park, mall or campus.',
  'Tell a friend where you are going and who you are meeting.',
  'Keep the conversation inside Alongside until you feel comfortable.',
  'Never share your home address or financial details.',
  'You can cancel, block or report at any time.',
];

class GuidelineSection {
  const GuidelineSection(this.title, this.body, this.icon);
  final String title;
  final String body;
  final IconData icon;
}

const List<GuidelineSection> kCommunityGuidelines = [
  GuidelineSection(
    'Adults only (18+)',
    'Alongside is strictly for adults aged 18 and above. Any account suspected of belonging to a minor is removed.',
    Icons.verified_user_rounded,
  ),
  GuidelineSection(
    'Respect comes first',
    'No harassment, hate speech, threats, sexual pressure or discriminatory language. A declined request is a complete answer — do not follow up repeatedly.',
    Icons.favorite_rounded,
  ),
  GuidelineSection(
    'Meet in public',
    'Choose busy public places for first meetups. Alongside shares only an approximate area by default; precise location is off unless you both explicitly opt in temporarily.',
    Icons.location_city_rounded,
  ),
  GuidelineSection(
    'Be real',
    'Use your real age, a recent photo and honest details. Impersonation, scams and fake profiles are removed.',
    Icons.badge_rounded,
  ),
  GuidelineSection(
    'Legal and safe activities only',
    'Do not use Alongside to organise anything illegal, unsafe or restricted. Smoking-related meetups are limited to adults and Alongside never sells or promotes tobacco — smoke-free alternatives are always welcome.',
    Icons.gavel_rounded,
  ),
  GuidelineSection(
    'No spam or solicitation',
    'Alongside is not a marketplace, dating service, or advertising board. Requests are rate-limited and unsolicited bulk messaging is blocked.',
    Icons.block_rounded,
  ),
  GuidelineSection(
    'Your privacy is yours',
    'Never post someone else\'s phone number, address, photos or private information. Report anything that feels off — moderators review every report.',
    Icons.shield_rounded,
  ),
];
