import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_scope.dart';
import 'core/app_theme.dart';
import 'core/firebase_config.dart';
import 'data/demo_repository.dart';
import 'data/firebase_repository.dart';
import 'data/sath_repository.dart';
import 'models/sath_user.dart';
import 'screens/auth/onboarding_screen.dart';
import 'screens/auth/profile_setup_screen.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/main_shell.dart';
import 'widgets/brand_logo.dart';
import 'widgets/gradient_button.dart';

/// Handles data-only push messages while the app is terminated/backgrounded.
/// Notification payloads are displayed by the operating system automatically.
@pragma('vm:entry-point')
Future<void> sathBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    if (!FirebaseConfig.isConfigured) return;
    await Firebase.initializeApp(options: FirebaseConfig.options);
  }
  debugPrint('Alongside background message received: ${message.messageId}');
}

/// Boots Alongside: decides between the real Firebase backend and the clearly
/// labelled local Demo Mode, then hands control to [SathApp].
class SathRoot extends StatefulWidget {
  const SathRoot({super.key, required this.preferences});

  final SharedPreferences preferences;

  @override
  State<SathRoot> createState() => _SathRootState();
}

class _SathRootState extends State<SathRoot> {
  late final AppSettings _settings = AppSettings(widget.preferences);
  SathRepository? _repository;
  Object? _error;
  bool _initializing = true;
  bool _demoRequested = false;

  @override
  void initState() {
    super.initState();
    _initialise();
  }

  Future<void> _initialise() async {
    setState(() {
      _initializing = true;
      _error = null;
    });
    final forceDemo = const bool.fromEnvironment('ALONGSIDE_FORCE_DEMO');
    if (!FirebaseConfig.isConfigured || _demoRequested || forceDemo) {
      final repository = DemoRepository(widget.preferences);
      if (!mounted) return;
      setState(() {
        _repository = repository;
        _initializing = false;
      });
      return;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: FirebaseConfig.options);
      }
      FirebaseMessaging.onBackgroundMessage(sathBackgroundHandler);
      final repository = FirebaseRepository();
      if (!mounted) return;
      setState(() {
        _repository = repository;
        _initializing = false;
      });
    } catch (error, stackTrace) {
      debugPrint(
        'Alongside: Firebase failed to initialise: $error\n$stackTrace',
      );
      if (!mounted) return;
      setState(() {
        _error = error;
        _initializing = false;
      });
    }
  }

  void _useDemoMode() {
    setState(() => _demoRequested = true);
    _initialise();
  }

  ThemeData _fallbackTheme(Brightness brightness) =>
      brightness == Brightness.dark ? SathTheme.dark : SathTheme.light;

  @override
  Widget build(BuildContext context) {
    if (_initializing) {
      return MaterialApp(
        title: 'Alongside',
        debugShowCheckedModeBanner: false,
        theme: _fallbackTheme(Brightness.light),
        darkTheme: _fallbackTheme(Brightness.dark),
        themeMode: _settings.themeMode,
        home: const SplashScreen(),
      );
    }
    if (_error != null || _repository == null) {
      return MaterialApp(
        title: 'Alongside',
        debugShowCheckedModeBanner: false,
        theme: _fallbackTheme(Brightness.light),
        darkTheme: _fallbackTheme(Brightness.dark),
        themeMode: _settings.themeMode,
        home: BackendErrorScreen(
          error: _error,
          onRetry: _initialise,
          onUseDemo: _useDemoMode,
        ),
      );
    }
    return SathApp(repository: _repository!, settings: _settings);
  }
}

class SathApp extends StatefulWidget {
  const SathApp({super.key, required this.repository, required this.settings});

  final SathRepository repository;
  final AppSettings settings;

  @override
  State<SathApp> createState() => _SathAppState();
}

class _SathAppState extends State<SathApp> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<PushMessage>? _pushSubscription;

  @override
  void initState() {
    super.initState();
    _pushSubscription = widget.repository.foregroundMessages.listen((message) {
      final messenger = _messengerKey.currentState;
      if (messenger == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (message.body.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(message.body, style: const TextStyle(fontSize: 12.5)),
                ],
              ],
            ),
          ),
        );
    });
  }

  @override
  void dispose() {
    _pushSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.settings,
      builder: (context, _) {
        return AppScope(
          repository: widget.repository,
          settings: widget.settings,
          child: MaterialApp(
            title: 'Alongside',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: _messengerKey,
            theme: SathTheme.light,
            darkTheme: SathTheme.dark,
            themeMode: widget.settings.themeMode,
            home: const AuthGate(),
          ),
        );
      },
    );
  }
}

/// Decides which top-level screen to show based on auth + profile state.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  SathRepository? _repository;
  Stream<String?>? _authStream;
  Stream<SathUser?>? _profileStream;
  String? _profileUid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = AppScope.of(context).repository;
    if (!identical(repository, _repository)) {
      _repository = repository;
      _authStream = repository.authUidStream();
      _profileStream = null;
      _profileUid = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    final repository = _repository;
    if (repository == null) return const SplashScreen();
    // AuthGate must rebuild when settings change (for example when onboarding
    // is marked as seen), otherwise the onboarding "Skip" button would leave
    // the user on a "Please wait…" state because AppScope itself does not
    // notify its dependents for settings-only changes.
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return StreamBuilder<String?>(
          stream: _authStream,
          builder: (context, authSnapshot) {
            if (authSnapshot.connectionState == ConnectionState.waiting &&
                !authSnapshot.hasData) {
              return const SplashScreen();
            }
            final uid = authSnapshot.data;
            if (uid == null) {
              if (!settings.onboardingSeen) return const OnboardingScreen();
              return const WelcomeScreen();
            }
            if (_profileUid != uid || _profileStream == null) {
              _profileUid = uid;
              _profileStream = repository.watchProfile(uid);
            }
            return StreamBuilder<SathUser?>(
              stream: _profileStream,
              builder: (context, profileSnapshot) {
                if (profileSnapshot.connectionState ==
                        ConnectionState.waiting &&
                    !profileSnapshot.hasData) {
                  return const SplashScreen();
                }
                final user = profileSnapshot.data;
                if (user == null) return const ProfileSetupScreen();
                if (user.suspended) return const SuspendedScreen();
                return MainShell(user: user);
              },
            );
          },
        );
      },
    );
  }
}

class SuspendedScreen extends StatelessWidget {
  const SuspendedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.gpp_bad_rounded,
                  color: AppColors.danger,
                  size: 36,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Account suspended',
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'This account has been suspended after a moderation review. If you believe this is a mistake, contact support@alongside.app.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 26),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => AppScope.of(context).repository.signOut(),
                  child: const Text('Sign out'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BackendErrorScreen extends StatelessWidget {
  const BackendErrorScreen({
    super.key,
    required this.error,
    required this.onRetry,
    required this.onUseDemo,
  });

  final Object? error;
  final VoidCallback onRetry;
  final VoidCallback onUseDemo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            children: [
              const Spacer(),
              const BrandMark(size: 70),
              const SizedBox(height: 26),
              Text(
                'Firebase couldn\'t start',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.inkColor,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Alongside is configured to use Firebase, but the connection failed. Check your Firebase project settings, internet connection, and dart-defines, then retry.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cardHighColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Text(
                    error.toString(),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.mutedColor,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
              const Spacer(),
              GradientButton(
                label: 'Try again',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onUseDemo,
                  child: const Text('Preview in Demo Mode instead'),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Demo Mode is local-only preview data. It is not connected to Firebase and is clearly labelled throughout the app.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
