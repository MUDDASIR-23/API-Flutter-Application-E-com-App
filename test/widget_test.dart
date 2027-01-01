import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sath/app.dart';
import 'package:sath/core/app_scope.dart';
import 'package:sath/core/app_theme.dart';
import 'package:sath/data/demo_repository.dart';
import 'package:sath/data/demo_seed.dart';
import 'package:sath/models/activity_post.dart';
import 'package:sath/models/app_notification.dart';
import 'package:sath/models/availability.dart';
import 'package:sath/models/meetup.dart';
import 'package:sath/models/meetup_request.dart';
import 'package:sath/models/report.dart';
import 'package:sath/models/sath_user.dart';
import 'package:sath/screens/auth/welcome_screen.dart';
import 'package:sath/screens/safety/community_guidelines_screen.dart';
import 'package:sath/widgets/safety_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _newPreferences() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Future<DemoRepository> _newRepository([SharedPreferences? prefs]) async {
  final resolved = prefs ?? await _newPreferences();
  return DemoRepository(resolved);
}

Future<DemoRepository> _signedInAsAhmed([SharedPreferences? prefs]) async {
  final repo = await _newRepository(prefs);
  await repo.signIn(
    email: 'ahmed@alongside.demo',
    password: DemoSeed.demoPassword,
  );
  return repo;
}

MeetupRequest _coffeeRequestFromAhmedToSara() {
  final now = DateTime.now();
  return MeetupRequest(
    id: '',
    participantIds: const ['demo_ahmed', 'demo_sara'],
    fromUserId: 'demo_ahmed',
    fromName: 'Ahmed',
    fromPhotoUrl: '',
    fromAge: 24,
    toUserId: 'demo_sara',
    toName: 'Sara',
    toPhotoUrl: '',
    toAge: 26,
    activityId: 'coffee',
    areaName: 'Model Town',
    city: 'Lahore',
    message: 'Coffee?',
    status: MeetupRequestStatus.pending,
    createdAt: now,
    expiresAt: now.add(const Duration(minutes: 30)),
  );
}

ActivityPost _chaiPostDraft() {
  final now = DateTime.now();
  return ActivityPost(
    id: '',
    ownerId: 'demo_ahmed',
    ownerName: 'Ahmed',
    ownerPhotoUrl: '',
    ownerAge: 24,
    activityId: 'chai',
    areaName: 'Gulberg',
    city: 'Lahore',
    startsAt: now.add(const Duration(minutes: 10)),
    durationMinutes: 30,
    peopleNeeded: 1,
    description: 'Cutting chai at a café — anyone free?',
    status: 'active',
    createdAt: now,
    expiresAt: now.add(const Duration(minutes: 40)),
  );
}

Availability _availabilityDraft(int durationMinutes) {
  final now = DateTime.now();
  return Availability(
    uid: 'demo_ahmed',
    name: 'Ahmed',
    age: 24,
    photoUrl: '',
    bio: 'Chai and walks.',
    city: 'Lahore',
    areaName: 'Gulberg',
    activityId: 'chai',
    durationMinutes: durationMinutes,
    activityIds: const ['chai', 'walk'],
    languages: const ['English', 'Urdu'],
    gender: 'Man',
    active: true,
    createdAt: now,
    expiresAt: now.add(Duration(minutes: durationMinutes)),
  );
}

void main() {
  group('DemoRepository auth and profile', () {
    test('signs into a seeded demo account and reads its profile', () async {
      final repo = await _newRepository();
      expect(repo.isDemo, isTrue);
      expect(repo.demoAccounts, isNotEmpty);

      await repo.signIn(
        email: 'ahmed@alongside.demo',
        password: DemoSeed.demoPassword,
      );

      expect(repo.currentUid, 'demo_ahmed');
      final profile = await repo.fetchProfile('demo_ahmed');
      expect(profile, isNotNull);
      expect(profile!.fullName, 'Ahmed');
      expect(profile.isDemo, isTrue);

      await expectLater(
        repo.signIn(
          email: 'ahmed@alongside.demo',
          password: 'not-the-password',
        ),
        throwsA(isA<SathException>()),
      );
    });

    test('rejects sign-up for under-18 profiles', () async {
      final repo = await _newRepository();
      await expectLater(
        repo.signUp(
          email: 'minor@sath.test',
          password: 'password123',
          profile: SathUser(
            uid: '',
            fullName: 'Too Young',
            photoUrl: '',
            age: 17,
            gender: '',
            bio: '',
            city: 'Lahore',
            areaName: 'Gulberg',
            activityIds: const ['chai'],
            languages: const ['English'],
            availabilityPrefs: const [],
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ),
        throwsA(isA<SathException>()),
      );
    });
  });

  group('DemoRepository availability', () {
    test('publishes availability and expires it when due', () async {
      final repo = await _signedInAsAhmed();

      await repo.publishAvailability(_availabilityDraft(0));
      var availability = await repo.watchMyAvailability('demo_ahmed').first;
      expect(availability, isNotNull);
      expect(availability!.active, isTrue);

      await repo.expireAvailabilityIfDue('demo_ahmed');
      availability = await repo.watchMyAvailability('demo_ahmed').first;
      expect(availability!.active, isFalse);

      final notifications = await repo.watchNotifications('demo_ahmed').first;
      expect(
        notifications.any(
          (notification) =>
              notification.type == AppNotificationType.availability,
        ),
        isTrue,
      );
    });

    test('coarsens approximate location and moves the live pin', () async {
      final repo = await _signedInAsAhmed();
      await repo.publishAvailability(_availabilityDraft(30));

      await repo.updateApproximateLocation(lat: 24.86123, lng: 67.01087);

      final profile = await repo.fetchProfile('demo_ahmed');
      expect(profile!.lat, 24.86);
      expect(profile.lng, 67.01);
      final availability = await repo.watchMyAvailability('demo_ahmed').first;
      expect(availability!.lat, 24.86);
      expect(availability.lng, 67.01);
    });
  });

  group('DemoRepository plans and requests', () {
    test('creates a plan and blocks duplicate pending requests', () async {
      final repo = await _signedInAsAhmed();

      final post = await repo.createActivityPost(_chaiPostDraft());
      expect(post.ownerId, 'demo_ahmed');
      expect(post.status, 'active');

      final active = await repo.watchActivePosts().first;
      expect(active.any((item) => item.id == post.id), isTrue);

      final sent = await repo.sendMeetupRequest(
        _coffeeRequestFromAhmedToSara(),
      );
      expect(sent.status, MeetupRequestStatus.pending);
      expect(sent.isOutgoingFor('demo_ahmed'), isTrue);

      await expectLater(
        repo.sendMeetupRequest(_coffeeRequestFromAhmedToSara()),
        throwsA(isA<SathException>()),
      );

      await repo.cancelRequest(sent.id);
      final cancelled = (await repo.watchRequests('demo_ahmed').first)
          .firstWhere((request) => request.id == sent.id);
      expect(cancelled.status, MeetupRequestStatus.cancelled);
    });

    test('accepting a request creates a meetup and private chat', () async {
      final repo = await _signedInAsAhmed();
      final sent = await repo.sendMeetupRequest(
        _coffeeRequestFromAhmedToSara(),
      );

      await repo.signOut();
      await repo.signIn(
        email: 'sara@alongside.demo',
        password: DemoSeed.demoPassword,
      );

      final incoming = await repo.watchRequests('demo_sara').first;
      expect(incoming.any((request) => request.id == sent.id), isTrue);

      await repo.respondToRequest(sent.id, accept: true);
      final accepted = (await repo.watchRequests('demo_sara').first).firstWhere(
        (request) => request.id == sent.id,
      );
      expect(accepted.status, MeetupRequestStatus.accepted);
      expect(accepted.meetupId, isNotNull);
      expect(accepted.chatId, accepted.meetupId);

      final meetup = await repo.fetchMeetup(accepted.meetupId!);
      expect(meetup, isNotNull);
      expect(meetup!.activityId, 'coffee');
      expect(
        meetup.participantIds,
        containsAll(const ['demo_ahmed', 'demo_sara']),
      );
      expect(meetup.isActive, isTrue);

      final chat = await repo.watchChat(accepted.chatId!).first;
      expect(chat, isNotNull);
      expect(chat!.meetupId, accepted.meetupId);

      await repo.sendMessage(
        chatId: accepted.chatId!,
        senderId: 'demo_sara',
        text: 'Hi Ahmed! Coffee sounds great.',
      );
      var messages = await repo.watchMessages(accepted.chatId!).first;
      expect(messages, hasLength(1));
      expect(messages.single.text, contains('Coffee sounds great'));
      expect(messages.single.isReadBy('demo_ahmed'), isFalse);

      await repo.markChatRead(accepted.chatId!, 'demo_ahmed');
      messages = await repo.watchMessages(accepted.chatId!).first;
      expect(messages.single.isReadBy('demo_ahmed'), isTrue);

      await repo.confirmMeetup(accepted.meetupId!);
      var updated = await repo.fetchMeetup(accepted.meetupId!);
      expect(updated!.status, MeetupStatus.scheduled);
      expect(updated.isConfirmedBy('demo_sara'), isTrue);

      await repo.signOut();
      await repo.signIn(
        email: 'ahmed@alongside.demo',
        password: DemoSeed.demoPassword,
      );
      await repo.confirmMeetup(accepted.meetupId!);
      updated = await repo.fetchMeetup(accepted.meetupId!);
      expect(updated!.status, MeetupStatus.confirmed);
      expect(updated.bothConfirmed, isTrue);
    });
  });

  group('DemoRepository safety', () {
    test('blocks, reports and unblocks a user', () async {
      final repo = await _signedInAsAhmed();

      await repo.blockUser(
        uid: 'demo_ahmed',
        blockedUid: 'demo_sara',
        blockedName: 'Sara',
      );
      var blocked = await repo.watchBlockedUsers('demo_ahmed').first;
      expect(blocked, hasLength(1));
      expect(blocked.single.name, 'Sara');

      await expectLater(
        repo.sendMeetupRequest(_coffeeRequestFromAhmedToSara()),
        throwsA(isA<SathException>()),
      );

      await repo.report(
        report: UserReport(
          id: '',
          reporterId: 'demo_ahmed',
          targetType: ReportTargetType.user,
          targetUserId: 'demo_sara',
          targetId: 'demo_sara',
          reason: 'Safety concern',
          details: 'Automated test report.',
          status: 'open',
          createdAt: DateTime.now(),
        ),
      );

      await repo.unblockUser(uid: 'demo_ahmed', blockedUid: 'demo_sara');
      blocked = await repo.watchBlockedUsers('demo_ahmed').first;
      expect(blocked, isEmpty);
    });

    test('deletes an account and can reset demo data', () async {
      final repo = await _signedInAsAhmed();

      await repo.deleteAccount(password: DemoSeed.demoPassword);
      expect(repo.currentUid, isNull);
      expect(await repo.fetchProfile('demo_ahmed'), isNull);

      await expectLater(
        repo.signIn(
          email: 'ahmed@alongside.demo',
          password: DemoSeed.demoPassword,
        ),
        throwsA(isA<SathException>()),
      );

      await repo.resetDemoData();
      expect(await repo.fetchProfile('demo_ahmed'), isNotNull);
    });
  });

  group('DemoRepository persistence', () {
    test('keeps session, plans and availability across instances', () async {
      final prefs = await _newPreferences();
      final first = await _signedInAsAhmed(prefs);
      final post = await first.createActivityPost(_chaiPostDraft());
      await first.publishAvailability(_availabilityDraft(30));

      final second = DemoRepository(prefs);
      expect(second.currentUid, 'demo_ahmed');

      final profile = await second.fetchProfile('demo_ahmed');
      expect(profile?.fullName, 'Ahmed');

      final posts = await second.watchMyPosts('demo_ahmed').first;
      expect(posts.any((item) => item.id == post.id), isTrue);

      final availability = await second.watchMyAvailability('demo_ahmed').first;
      expect(availability, isNotNull);
      expect(availability!.active, isTrue);
    });
  });

  group('Alongside UI smoke tests', () {
    testWidgets('welcome screen shows branding and demo accounts', (
      tester,
    ) async {
      final prefs = await _newPreferences();
      final repo = DemoRepository(prefs);
      await tester.pumpWidget(
        AppScope(
          repository: repo,
          settings: AppSettings(prefs),
          child: MaterialApp(
            theme: SathTheme.dark,
            home: const WelcomeScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Alongside'), findsOneWidget);
      expect(find.text("Don't do it\nalone."), findsOneWidget);
      expect(find.textContaining('Ahmed'), findsWidgets);
      expect(find.textContaining('DEMO'), findsWidgets);
    });

    testWidgets('community guidelines render the safety rules', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SathTheme.dark,
          home: const CommunityGuidelinesScreen(),
        ),
      );
      await tester.pump();

      expect(find.text('Community Guidelines'), findsOneWidget);
      expect(find.text('Adults only (18+)'), findsOneWidget);
      expect(find.text('Meet in public'), findsOneWidget);
    });

    testWidgets('onboarding Skip marks onboarding seen and opens Welcome', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = DemoRepository(prefs);
      final settings = AppSettings(prefs);
      await tester.pumpWidget(SathApp(repository: repo, settings: settings));
      await tester.pumpAndSettle();

      expect(find.text('Find someone\nfor right now'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(settings.onboardingSeen, isTrue);
      expect(find.text('Create account'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('demo mode: welcome → demo sign in → tabs and create menu', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({'sath_onboarding_seen': true});
      final prefs = await SharedPreferences.getInstance();
      final repo = DemoRepository(prefs);
      await tester.pumpWidget(
        SathApp(repository: repo, settings: AppSettings(prefs)),
      );
      await tester.pumpAndSettle();

      // Welcome screen → tap a demo account.
      expect(find.text("Don't do it\nalone."), findsOneWidget);
      final demoAccount = find.text('Ahmed, 24');
      await tester.scrollUntilVisible(
        demoAccount,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(demoAccount);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Home tab should render cleanly',
      );

      // Home tab with the local-only demo notice and 5-item navigation.
      expect(repo.currentUid, 'demo_ahmed');
      expect(find.textContaining('local sample people only'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Discover'), findsWidgets);
      expect(find.text('Create'), findsOneWidget);
      expect(find.text('Meetups'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);
      // Ahmed has a live seeded availability window in Demo Mode.
      expect(find.text('Change window'), findsOneWidget);
      expect(find.text('See who else is free right now'), findsOneWidget);

      // Create (+) opens the real action sheet; "Browse people nearby" jumps
      // to Discover.
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Create sheet should render cleanly',
      );
      expect(find.text('What\'s the move?'), findsOneWidget);
      await tester.tap(find.text('Browse people nearby'));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Discover tab should render cleanly',
      );
      expect(
        find.text('Real people, real plans, right around you.'),
        findsOneWidget,
      );

      // Sending a meetup request from Discover must close the sheet cleanly.
      // Regression: the sheet's intro controller used to be disposed while the
      // sheet was still animating out, which crashed the app.
      await tester.tap(find.textContaining('Ask to ').first);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Request sheet should render cleanly',
      );
      expect(find.text('Send a meetup request'), findsOneWidget);
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Closing the request sheet should not crash',
      );
      expect(find.text('Send a meetup request'), findsNothing);

      // Meetups tab.
      await tester.tap(find.byIcon(Icons.event_note_outlined));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Meetups tab should render cleanly',
      );
      expect(
        find.text('Requests, plans and private meetup chats.'),
        findsOneWidget,
      );

      // Profile tab.
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Profile tab should render cleanly',
      );
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.textContaining('Member since'), findsOneWidget);

      // Back to Home.
      await tester.tap(find.byIcon(Icons.home_outlined));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Home tab should render cleanly again',
      );
      expect(find.textContaining('local sample people only'), findsOneWidget);

      // Dispose the tree so periodic timers are cancelled cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('discover map shows live demo pins and opens a request', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({'sath_onboarding_seen': true});
      final prefs = await SharedPreferences.getInstance();
      final repo = await _signedInAsAhmed(prefs);
      await tester.pumpWidget(
        SathApp(repository: repo, settings: AppSettings(prefs)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.explore_outlined));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Switch Discover to the map mode.
      await tester.tap(find.text('Map'));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Nearby map should render cleanly',
      );
      expect(find.byKey(const ValueKey('nearby-map')), findsOneWidget);
      expect(find.text('Approx. areas · exact GPS private'), findsOneWidget);
      expect(find.text('Demo map · sample people only'), findsOneWidget);
      expect(find.text('7 live'), findsOneWidget);
      expect(find.text('5 plans'), findsOneWidget);
      expect(find.byKey(const ValueKey('map-me')), findsOneWidget);

      // Tapping a seeded pin opens its summary card with a real request action.
      final saraPin = find.byKey(const ValueKey('map-person-demo_sara'));
      expect(saraPin, findsOneWidget);
      await tester.tap(saraPin);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Sara, 26'), findsOneWidget);
      expect(find.text('Ask to join'), findsOneWidget);

      await tester.tap(find.text('Ask to join'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Send a meetup request'), findsOneWidget);
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Send a meetup request'), findsNothing);

      // Dispose the tree so periodic timers are cancelled cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('report sheet validates, submits and closes cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = DemoRepository(prefs);
      await repo.signIn(
        email: 'ahmed@alongside.demo',
        password: DemoSeed.demoPassword,
      );

      await tester.pumpWidget(
        AppScope(
          repository: repo,
          settings: AppSettings(prefs),
          child: MaterialApp(
            theme: SathTheme.dark,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => showReportSheet(
                      context,
                      targetUserId: 'demo_bilal',
                      targetType: ReportTargetType.user,
                      targetId: 'demo_bilal',
                      contextLabel: 'Profile of Bilal',
                    ),
                    child: const Text('Open report sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open report sheet'));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Report sheet should render cleanly',
      );
      expect(find.text('Report'), findsOneWidget);

      // Submitting without a reason shows inline validation.
      await tester.ensureVisible(find.text('Send report'));
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a reason first.'), findsOneWidget);

      await tester.ensureVisible(find.text('Safety concern'));
      await tester.tap(find.text('Safety concern'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Send report'));
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();

      // Regression: disposing the details controller right after pop crashed
      // the still-animating sheet.
      expect(
        tester.takeException(),
        isNull,
        reason: 'Closing the report sheet should not crash',
      );
      expect(find.text('Report'), findsNothing);
      expect(
        find.text('Report sent. Our moderation team will review it.'),
        findsOneWidget,
      );

      // Dispose the tree so periodic timers are cancelled cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
