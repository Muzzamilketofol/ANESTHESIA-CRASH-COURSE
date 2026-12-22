import 'portal.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'login_screen.dart';
import 'dashboard_screen.dart';
import 'onboarding_screen.dart';
import 'waiting_room_screen.dart';
import 'library_config.dart';
import 'cache_service.dart';
import 'study_theme.dart';

final readingScale = ValueNotifier<double>(1);
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

FirebaseOptions _firebaseOptions() {
  if (kIsWeb && const bool.fromEnvironment('STAGING_PREVIEW')) {
    const options = FirebaseOptions(
      apiKey: String.fromEnvironment('apiKey'),
      appId: String.fromEnvironment('appId'),
      messagingSenderId: String.fromEnvironment('messagingSenderId'),
      projectId: String.fromEnvironment('projectId'),
      authDomain: String.fromEnvironment('authDomain'),
      storageBucket: String.fromEnvironment('storageBucket'),
    );
    if (options.projectId.isEmpty ||
        options.projectId == DefaultFirebaseOptions.web.projectId) {
      throw StateError('A separate staging project is required.');
    }
    return options;
  }
  return DefaultFirebaseOptions.currentPlatform;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const demo = bool.fromEnvironment('LOCAL_EMULATORS');
  await Firebase.initializeApp(
    options: demo
        ? const FirebaseOptions(
            apiKey: 'demo-local',
            appId: '1:123456:web:00000000000000001',
            messagingSenderId: '123456',
            projectId: 'demo-anesthesia-release',
            authDomain: 'demo-anesthesia-release.firebaseapp.com',
          )
        : _firebaseOptions(),
  );
  if (demo) {
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 8913);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8912);
  }

  if (!kIsWeb) {
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.playIntegrity,
      appleProvider: AppleProvider.deviceCheck,
    );
  }

  // Firestore Offline Persistence
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  await CacheService.init();
  await loadLibraryConfig();
  // Fire and forget background caching
  // preloadAllMCQsInBackground();

  final prefs = await SharedPreferences.getInstance();
  readingScale.value = prefs.getDouble('reading_scale') ?? 1;
  final savedTheme = prefs.getString('theme_mode');
  if (savedTheme == 'light')
    themeNotifier.value = ThemeMode.light;
  else if (savedTheme == 'dark')
    themeNotifier.value = ThemeMode.dark;

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          title: 'Anesthesia Crash Course',
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,
          theme: buildStudyTheme(Brightness.light),
          darkTheme: buildStudyTheme(Brightness.dark),
          home: const RootGuard(),
        );
      },
    );
  }
}

class RootGuard extends StatefulWidget {
  const RootGuard({super.key});

  @override
  State<RootGuard> createState() => _RootGuardState();
}

class _RootGuardState extends State<RootGuard> {
  bool? _hasSeenIntro;

  @override
  void initState() {
    super.initState();
    _checkIntro();
  }

  Future<void> _checkIntro() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _hasSeenIntro = prefs.getBool('has_seen_intro') ?? false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSeenIntro == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!_hasSeenIntro!) {
      return const OnboardingScreen();
    }
    return const AuthGuard();
  }
}

class AuthGuard extends StatefulWidget {
  const AuthGuard({super.key});

  @override
  State<AuthGuard> createState() => _AuthGuardState();
}

class _AuthGuardState extends State<AuthGuard> {
  late final _authChanges = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        if (CacheService.protected) {
          if (user.isAnonymous) return const LoginScreen();
          return PortalHome(user.uid, key: ValueKey(user.uid));
        }
        if (user.isAnonymous) return DashboardScreen(key: ValueKey(user.uid));
        return _SignedInHome(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

class _SignedInHome extends StatefulWidget {
  const _SignedInHome({super.key, required this.uid});

  final String uid;

  @override
  State<_SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends State<_SignedInHome> {
  late final _profile = FirebaseFirestore.instance
      .collection('users')
      .doc(widget.uid)
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data?.data()?['status'] == 'pending') {
          return const WaitingRoomScreen();
        }
        return const DashboardScreen();
      },
    );
  }
}
