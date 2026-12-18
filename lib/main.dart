import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'login_screen.dart';
import 'dashboard_screen.dart';
import 'onboarding_screen.dart';
import 'waiting_room_screen.dart';
import 'library_config.dart';
import 'cache_service.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  await CacheService.init();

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

  await loadLibraryConfig();
  // Fire and forget background caching
  // preloadAllMCQsInBackground(); 

  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('theme_mode');
  if (savedTheme == 'light') themeNotifier.value = ThemeMode.light;
  else if (savedTheme == 'dark') themeNotifier.value = ThemeMode.dark;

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
          // --- LIGHT THEME ---
          theme: ThemeData(
            brightness: Brightness.light,
            textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme).apply(
              bodyColor: const Color(0xFF0A192F), 
              displayColor: const Color(0xFF0A192F),
            ),
            primaryColor: const Color(0xFF007AFF), 
            scaffoldBackgroundColor: const Color(0xFFF8F9FA), 
            cardColor: Colors.white, 
            appBarTheme: AppBarTheme(
              backgroundColor: const Color(0xFFF8F9FA),
              foregroundColor: const Color(0xFF0A192F),
              elevation: 0,
              centerTitle: true,
              iconTheme: const IconThemeData(color: Color(0xFF007AFF)),
              titleTextStyle: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0A192F),
                letterSpacing: -0.5,
              ),
            ),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF007AFF),
              secondary: Color(0xFF007AFF),
              surface: Colors.white,
              background: Color(0xFFF8F9FA),
            ),
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: CupertinoPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              },
            ),
          ),
          // --- DARK THEME (SLEEK MEDICAL MODERN) ---
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).apply(
              bodyColor: const Color(0xFFE6F1FF), // Crisp White
              displayColor: const Color(0xFFE6F1FF),
            ),
            primaryColor: const Color(0xFF64FFDA), // Vibrant Cyan
            scaffoldBackgroundColor: const Color(0xFF0A192F), // Deep Navy
            cardColor: const Color(0xFF112240), // Slightly lighter Navy for cards
            appBarTheme: AppBarTheme(
              backgroundColor: const Color(0xFF0A192F),
              foregroundColor: const Color(0xFFE6F1FF),
              elevation: 0,
              centerTitle: true,
              iconTheme: const IconThemeData(color: Color(0xFF64FFDA)),
              titleTextStyle: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFE6F1FF),
                letterSpacing: -0.5,
              ),
            ),
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF64FFDA),
              secondary: Color(0xFF64FFDA),
              surface: Color(0xFF112240),
              background: Color(0xFF0A192F),
            ),
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: CupertinoPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              },
            ),
          ),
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
    setState(() {
      _hasSeenIntro = prefs.getBool('has_seen_intro') ?? false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSeenIntro == null) {
      return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const Center(child: CircularProgressIndicator()));
    }
    if (!_hasSeenIntro!) {
      return const OnboardingScreen();
    }
    return const AuthGuard();
  }
}

// ================== THE REAL-TIME SECURITY GUARD ==================
class AuthGuard extends StatelessWidget {
  const AuthGuard({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          // Updated to use Theme colors
          return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const Center(child: CircularProgressIndicator()));
        }

        final user = authSnapshot.data;

        if (user == null) {
          return const LoginScreen();
        }

        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
          builder: (context, docSnapshot) {
            if (docSnapshot.connectionState == ConnectionState.waiting) {
              return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const Center(child: CircularProgressIndicator()));
            }

            if (docSnapshot.hasData && docSnapshot.data!.exists) {
              final userData = docSnapshot.data!.data() as Map<String, dynamic>;
              final cloudSessionId = userData['currentSession'] as String?;

              return FutureBuilder<SharedPreferences>(
                future: SharedPreferences.getInstance(),
                builder: (context, prefsSnapshot) {
                  if (!prefsSnapshot.hasData) return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const SizedBox());



                  if (user.isAnonymous) {
                    return const DashboardScreen();
                  }

                  if (userData['status'] == 'pending') {
                    return const WaitingRoomScreen();
                  }

                  return const DashboardScreen();
                },
              );
            }

            return const DashboardScreen();
          },
        );
      },
    );
  }
}