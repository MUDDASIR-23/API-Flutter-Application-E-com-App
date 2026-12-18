import '../core/location_utils.dart';
import '../models/activity_post.dart';
import '../models/availability.dart';
import '../models/sath_user.dart';
import 'sath_repository.dart';

/// Fixed, fictional preview profiles used ONLY in Demo Mode. They are written
/// to local device storage and are never uploaded to Firebase.
class DemoSeed {
  DemoSeed._();

  static const double centerLat = 31.52;
  static const double centerLng = 74.36;
  static const String demoPassword = 'demo1234';

  static const List<DemoAccountInfo> accounts = [
    DemoAccountInfo(
      uid: 'demo_ahmed',
      name: 'Ahmed',
      age: 24,
      email: 'ahmed@alongside.demo',
      password: demoPassword,
      headline: 'Chai · Walk',
    ),
    DemoAccountInfo(
      uid: 'demo_sara',
      name: 'Sara',
      age: 26,
      email: 'sara@alongside.demo',
      password: demoPassword,
      headline: 'Coffee · Study',
    ),
    DemoAccountInfo(
      uid: 'demo_bilal',
      name: 'Bilal',
      age: 27,
      email: 'bilal@alongside.demo',
      password: demoPassword,
      headline: 'Gym · Gaming',
    ),
    DemoAccountInfo(
      uid: 'demo_hina',
      name: 'Hina',
      age: 23,
      email: 'hina@alongside.demo',
      password: demoPassword,
      headline: 'Study · Chai',
    ),
  ];

  static List<SathUser> users(DateTime now) {
    SathUser build({
      required String uid,
      required String name,
      required int age,
      required String gender,
      required String bio,
      required String city,
      required String area,
      required List<String> activities,
      required List<String> languages,
      required List<String> prefs,
      required double lat,
      required double lng,
      required int joinedHoursAgo,
    }) {
      final coarseLat = LocationUtils.coarsen(lat);
      final coarseLng = LocationUtils.coarsen(lng);
      return SathUser(
        uid: uid,
        fullName: name,
        photoUrl: '',
        age: age,
        gender: gender,
        bio: bio,
        city: city,
        areaName: area,
        activityIds: activities,
        languages: languages,
        availabilityPrefs: prefs,
        lat: coarseLat,
        lng: coarseLng,
        geohash: LocationUtils.geohash(coarseLat, coarseLng),
        createdAt: now.subtract(Duration(hours: joinedHoursAgo)),
        updatedAt: now.subtract(Duration(hours: joinedHoursAgo)),
        isDemo: true,
      );
    }

    return [
      build(
        uid: 'demo_ahmed',
        name: 'Ahmed',
        age: 24,
        gender: 'Man',
        bio: 'Chai, cricket and long walks. Always up for a good conversation.',
        city: 'Lahore',
        area: 'Gulberg',
        activities: ['chai', 'walk', 'coffee', 'hangout'],
        languages: ['English', 'Urdu', 'Punjabi'],
        prefs: ['Weekday evenings', 'Weekend mornings'],
        lat: 31.5294,
        lng: 74.3694,
        joinedHoursAgo: 92,
      ),
      build(
        uid: 'demo_sara',
        name: 'Sara',
        age: 26,
        gender: 'Woman',
        bio: 'Coffee enthusiast, design student and part-time overthinker.',
        city: 'Lahore',
        area: 'Model Town',
        activities: ['coffee', 'study', 'talk', 'shopping'],
        languages: ['English', 'Urdu'],
        prefs: ['Weekday afternoons', 'Weekend evenings'],
        lat: 31.5094,
        lng: 74.3494,
        joinedHoursAgo: 14,
      ),
      build(
        uid: 'demo_bilal',
        name: 'Bilal',
        age: 27,
        gender: 'Man',
        bio:
            'Gym in the morning, gaming at night. Looking for a workout buddy.',
        city: 'Lahore',
        area: 'Johar Town',
        activities: ['gym', 'gaming', 'lunch', 'hangout'],
        languages: ['English', 'Urdu'],
        prefs: ['Weekday mornings', 'Late nights'],
        lat: 31.5414,
        lng: 74.3494,
        joinedHoursAgo: 38,
      ),
      build(
        uid: 'demo_hina',
        name: 'Hina',
        age: 23,
        gender: 'Woman',
        bio: 'Bookworm, street-food explorer and a loyal chai person.',
        city: 'Lahore',
        area: 'Cantt',
        activities: ['chai', 'study', 'shopping', 'lunch'],
        languages: ['English', 'Urdu', 'Hindi'],
        prefs: ['Weekday afternoons', 'Weekend mornings'],
        lat: 31.4994,
        lng: 74.3794,
        joinedHoursAgo: 5,
      ),
      build(
        uid: 'demo_usman',
        name: 'Usman',
        age: 29,
        gender: 'Man',
        bio: 'Weekend cook, cricket fan and a genuinely decent listener.',
        city: 'Lahore',
        area: 'Allama Iqbal Town',
        activities: ['lunch', 'dinner', 'walk', 'talk'],
        languages: ['English', 'Urdu', 'Punjabi'],
        prefs: ['Weekend evenings', 'Weekday evenings'],
        lat: 31.5284,
        lng: 74.3384,
        joinedHoursAgo: 61,
      ),
      build(
        uid: 'demo_zara',
        name: 'Zara',
        age: 25,
        gender: 'Woman',
        bio: 'Designer by day, arcade gamer by night. Big on good coffee.',
        city: 'Lahore',
        area: 'DHA',
        activities: ['coffee', 'gaming', 'shopping', 'hangout'],
        languages: ['English', 'Urdu'],
        prefs: ['Weekend evenings', 'Late nights'],
        lat: 31.5198,
        lng: 74.3894,
        joinedHoursAgo: 27,
      ),
      build(
        uid: 'demo_daniyal',
        name: 'Daniyal',
        age: 22,
        gender: 'Man',
        bio: 'University student. Need a study partner who actually studies.',
        city: 'Lahore',
        area: 'Garden Town',
        activities: ['study', 'coffee', 'gaming', 'talk'],
        languages: ['English', 'Urdu'],
        prefs: ['Weekday evenings', 'Late nights'],
        lat: 31.5474,
        lng: 74.3694,
        joinedHoursAgo: 2,
      ),
      build(
        uid: 'demo_mahnoor',
        name: 'Mahnoor',
        age: 28,
        gender: 'Woman',
        bio: 'Doctor, dog lover and a sunset walk regular.',
        city: 'Lahore',
        area: 'Township',
        activities: ['walk', 'coffee', 'dinner', 'talk'],
        languages: ['English', 'Urdu'],
        prefs: ['Weekday evenings', 'Weekend mornings'],
        lat: 31.4874,
        lng: 74.3494,
        joinedHoursAgo: 75,
      ),
    ];
  }

  /// Seeded availability entries. Durations are chosen so the preview always
  /// has a healthy mix of people free right now, 15/30/60-minute windows.
  static Map<String, Availability> availability(
    List<SathUser> users,
    DateTime now,
  ) {
    const plan = <String, (String, int, int)>{
      // uid: (activityId, durationMinutes, secondsRemaining)
      'demo_ahmed': ('chai', 30, 1450),
      'demo_sara': ('coffee', 60, 3120),
      'demo_bilal': ('gym', 30, 920),
      'demo_hina': ('study', 60, 2650),
      'demo_usman': ('lunch', 30, 1180),
      'demo_zara': ('gaming', 60, 2010),
      'demo_daniyal': ('study', 30, 740),
      'demo_mahnoor': ('walk', 60, 3480),
    };
    final result = <String, Availability>{};
    for (final user in users) {
      final entry = plan[user.uid];
      if (entry == null) continue;
      final (activityId, duration, secondsLeft) = entry;
      result[user.uid] = Availability(
        uid: user.uid,
        name: user.fullName,
        age: user.age,
        photoUrl: user.photoUrl,
        bio: user.bio,
        city: user.city,
        areaName: user.areaName,
        activityId: activityId,
        durationMinutes: duration,
        activityIds: user.activityIds,
        languages: user.languages,
        gender: user.gender,
        lat: user.lat,
        lng: user.lng,
        geohash: user.geohash,
        active: true,
        createdAt: now.subtract(Duration(minutes: 2 + (user.uid.length % 4))),
        expiresAt: now.add(Duration(seconds: secondsLeft)),
        isDemo: true,
      );
    }
    return result;
  }

  static List<ActivityPost> posts(List<SathUser> users, DateTime now) {
    final byUid = {for (final user in users) user.uid: user};
    ActivityPost post({
      required String ownerId,
      required String activityId,
      required String description,
      required int duration,
      required int people,
      required Duration startsIn,
      required Duration createdAtAgo,
    }) {
      final owner = byUid[ownerId]!;
      final startsAt = now.add(startsIn);
      return ActivityPost(
        id: 'demo_post_$ownerId',
        ownerId: owner.uid,
        ownerName: owner.fullName,
        ownerPhotoUrl: owner.photoUrl,
        ownerAge: owner.age,
        activityId: activityId,
        areaName: owner.areaName,
        city: owner.city,
        startsAt: startsAt,
        durationMinutes: duration,
        peopleNeeded: people,
        description: description,
        status: 'active',
        createdAt: now.subtract(createdAtAgo),
        expiresAt: startsAt.add(Duration(minutes: duration)),
        lat: owner.lat,
        lng: owner.lng,
        geohash: owner.geohash,
        isDemo: true,
      );
    }

    return [
      post(
        ownerId: 'demo_ahmed',
        activityId: 'chai',
        description: 'Cutting chai at a café in Gulberg — anyone free?',
        duration: 30,
        people: 2,
        startsIn: Duration.zero,
        createdAtAgo: const Duration(minutes: 4),
      ),
      post(
        ownerId: 'demo_sara',
        activityId: 'coffee',
        description:
            'Working on a project at a coffee shop. Would love company.',
        duration: 45,
        people: 1,
        startsIn: Duration.zero,
        createdAtAgo: const Duration(minutes: 8),
      ),
      post(
        ownerId: 'demo_bilal',
        activityId: 'gaming',
        description:
            'Casual co-op session later today. Mic optional, vibes mandatory.',
        duration: 60,
        people: 1,
        startsIn: const Duration(minutes: 95),
        createdAtAgo: const Duration(minutes: 20),
      ),
      post(
        ownerId: 'demo_hina',
        activityId: 'study',
        description: 'Library sprint — let\'s keep each other off our phones.',
        duration: 60,
        people: 1,
        startsIn: Duration.zero,
        createdAtAgo: const Duration(minutes: 6),
      ),
      post(
        ownerId: 'demo_mahnoor',
        activityId: 'walk',
        description: 'Evening walk at a public park. Chai after if you\'re in.',
        duration: 45,
        people: 2,
        startsIn: const Duration(minutes: 40),
        createdAtAgo: const Duration(minutes: 12),
      ),
    ];
  }
}
