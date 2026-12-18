import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'analytics_screen.dart' deferred as analytics;
import 'planner_screen.dart' deferred as planner;
import 'login_screen.dart';
import 'quiz_screen.dart' deferred as quiz;
import 'library_config.dart';
import 'notebook_screen.dart' deferred as notebook;
import 'onboarding_screen.dart';
import 'main.dart';
import 'cache_service.dart';
import 'settings_screen.dart';
import 'must_do_topics_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Set<String> _pausedChapters = {};
  bool _isLoading = true;
  int _selectedIndex = 0;
  bool _updateAvailable = false;
  Map<String, bool> _featureFlags = {
    'daily_grind_enabled': true,
    'mock_exam_enabled': true,
    'search_enabled': true,
    'notebook_enabled': true,
  };

  @override
  void initState() {
    super.initState();
    _loadPausedState();
    _checkForUpdate();
    _updateLastSeen();
    _loadFeatureFlags();
  }

  Future<void> _loadFeatureFlags() async {
    try {
      final settingsDoc = await FirebaseFirestore.instance.collection('config').doc('settings').get();
      if (settingsDoc.exists && mounted) {
        final data = settingsDoc.data() ?? {};
        setState(() {
          _featureFlags = {
            'daily_grind_enabled': data['daily_grind_enabled'] ?? true,
            'mock_exam_enabled': data['mock_exam_enabled'] ?? true,
            'search_enabled': data['search_enabled'] ?? true,
            'notebook_enabled': data['notebook_enabled'] ?? true,
          };
        });
      }
    } catch (e) {
      debugPrint('Failed to load feature flags: $e');
    }
  }

  Future<void> _updateLastSeen() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
          'lastSeen': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Failed to update last seen: $e');
      }
    }
  }

  Future<void> _checkForUpdate() async {
    final hasUpdate = await CacheService.checkForBundleUpdate();
    if (mounted) {
      setState(() => _updateAvailable = hasUpdate);
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadPausedState() async {
    if (bookData.isEmpty) {
      await loadLibraryConfig();
    }
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    
    Set<String> activePauses = {};
    for (String key in keys) {
      if (key.startsWith('progress_')) {
        activePauses.add(key);
      }
    }
    
    setState(() {
      _pausedChapters = activePauses;
      _isLoading = false;
    });
  }

  int _extractNumber(String text) {
    final match = RegExp(r'\d+').firstMatch(text);
    return match != null ? int.parse(match.group(0)!) : 9999; 
  }

  Future<bool> _checkGlobalPremiumAccess() async {
    final user = FirebaseAuth.instance.currentUser;
    // Beta testing: full access for all users
    return user != null;
  }

  void _showPaywallDialog() {
    final isGuest = FirebaseAuth.instance.currentUser?.isAnonymous ?? false;
    showDialog(
       context: context,
       builder: (context) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Premium Feature 🔒', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Text(
            isGuest 
              ? 'Please signup to use the features or contact administrator at anesthesiacrashcourse@gmail.com'
              : 'To access more chapters and features, please sign up or contact:\n\nanesthesiacrashcourse@gmail.com', 
            style: const TextStyle(fontSize: 16)
          ),
          actions: [
             TextButton(
               onPressed: () => Navigator.pop(context), 
               child: const Text('Got it', style: TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.bold))
             )
          ]
       )
    );
  }

  void _openChapterMenu(BuildContext context, Map<String, dynamic> book) {
    List<String> chapters = List<String>.from(book['chapters'] ?? []);
    chapters.sort((a, b) => _extractNumber(a).compareTo(_extractNumber(b)));

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor, // <-- DYNAMIC DARK MODE COLOR
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey.shade500, borderRadius: BorderRadius.circular(10))),
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Row(
                  children: [
                    Icon(Icons.menu_book_rounded, color: book['color'], size: 28),
                    const SizedBox(width: 12),
                    Expanded(child: Text(book['bookTitle'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.5))),
                    IconButton(
                      icon: const Icon(Icons.cloud_download_rounded, color: Colors.grey),
                      tooltip: 'Download Book for Offline Mode',
                      onPressed: () async {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Downloading for offline use... ☁️'), duration: Duration(seconds: 2)));
                        try {
                          await FirebaseFirestore.instance.collection('mcq_volumes').doc(book['bookTitle']).collection('questions').get(const GetOptions(source: Source.server));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Book is now available offline! ✅'), backgroundColor: Colors.green));
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to download: $e'), backgroundColor: Colors.red));
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: chapters.length,
                  itemBuilder: (context, index) {
                    String chapterName = chapters[index];
                    String progressKey = 'progress_${book['folder']}_$chapterName';
                    bool isPaused = _pausedChapters.contains(progressKey);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                      title: Text(chapterName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                      trailing: isPaused 
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.pause_circle_filled_rounded, size: 16, color: Colors.orange.shade700),
                                const SizedBox(width: 6),
                                Text('Paused', style: TextStyle(color: Colors.orange.shade800, fontSize: 12, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          )
                        : const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      onTap: () async {
                        Navigator.pop(context);
                        
                        final user = FirebaseAuth.instance.currentUser;
                        // Beta testing: all chapters unlocked for all users
                        bool hasAccess = user != null;

                        if (!hasAccess) {
                            _showPaywallDialog();
                            return;
                        }

                        await quiz.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => quiz.QuizScreen(bookTitle: book['folder'], chapterTitle: chapterName, isMockExam: false))).then((_) => _loadPausedState());
                      },
                    );
                  },
                ),
              )
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (_isLoading) return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const Center(child: CircularProgressIndicator()));

    final List<Widget> pages = [
      _buildHomeTab(context, user),
      const SizedBox(), // Search intercept
      const SizedBox(), // Planner intercept
      const SettingsScreen(),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (user?.isAnonymous ?? false)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF007AFF), Color(0xFF00C6FF)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF007AFF).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.stars_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Guest Mode — Create account for full access!',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (context) => const LoginScreen()),
                          (route) => false,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF007AFF),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: const Text(
                      'Sign Up',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          BottomNavigationBar(
            currentIndex: _selectedIndex,
            backgroundColor: Theme.of(context).cardColor,
            selectedItemColor: Theme.of(context).primaryColor,
            unselectedItemColor: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.5) ?? Colors.grey,
            type: BottomNavigationBarType.fixed,
            onTap: (index) async {
              if (index == 1) {
                if (_featureFlags['search_enabled'] == true) {
                  showSearch(context: context, delegate: GlobalSearchDelegate());
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Search is currently disabled.'), backgroundColor: Colors.orange));
                }
              } else if (index == 2) {
                 await planner.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => planner.PlannerScreen()));
              } else {
                 setState(() => _selectedIndex = index);
              }
            },
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
              BottomNavigationBarItem(icon: Icon(Icons.search_rounded), label: 'Search'),
              BottomNavigationBarItem(icon: Icon(Icons.calendar_month_rounded), label: 'Planner'),
              BottomNavigationBarItem(icon: Icon(Icons.settings_rounded), label: 'Settings'),
            ]
          ),
        ],
      ),
      body: SafeArea(child: pages[_selectedIndex]),
    );
  }

  Widget _buildHomeTab(BuildContext context, User? user) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Anesthesia Crash Course', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  IconButton(
                    icon: Icon(themeNotifier.value == ThemeMode.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Theme.of(context).primaryColor),
                    onPressed: () {
                      themeNotifier.value = themeNotifier.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
                    },
                  ),
                  IconButton(icon: Icon(Icons.bar_chart_rounded, color: Theme.of(context).primaryColor), onPressed: () async { await analytics.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => analytics.AnalyticsScreen())); }),
                ],
              ),
            ],
          ),
        ),
          // ================= BROADCASTER BANNER =================
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('global_announcements').orderBy('timestamp', descending: true).limit(1).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const SizedBox();
              var doc = snapshot.data!.docs.first;
              if (doc['isActive'] == false) return const SizedBox();
              
              // Check scheduled start/expiry for client-side scheduling
              final data = doc.data() as Map<String, dynamic>;
              final now = DateTime.now();
              if (data.containsKey('scheduledStart') && data['scheduledStart'] != null) {
                final start = (data['scheduledStart'] as Timestamp).toDate();
                if (now.isBefore(start)) return const SizedBox();
              }
              if (data.containsKey('scheduledExpiry') && data['scheduledExpiry'] != null) {
                final expiry = (data['scheduledExpiry'] as Timestamp).toDate();
                if (now.isAfter(expiry)) return const SizedBox();
              }
              
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                color: Colors.blueAccent.withOpacity(0.15),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_rounded, color: Colors.blueAccent),
                    const SizedBox(width: 12),
                    Expanded(child: Text(doc['message'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.blueAccent))),
                  ],
                ),
              );
            }
          ),
          
          if (_updateAvailable)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.1),
                border: Border.all(color: Colors.redAccent),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.system_update_rounded, color: Colors.redAccent),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'A database update is available! Go to Settings > Download Database.',
                      style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => setState(() => _selectedIndex = 3),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                    child: const Text('Update'),
                  ),
                ],
              ),
            ),
          
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadPausedState,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Welcome back,', style: TextStyle(fontSize: 14, color: Colors.grey.shade500, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(user?.email ?? 'Resident', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: -0.5))),
                        ],
                      ),
                      const SizedBox(height: 30),

                // ================= DAILY GRIND BUTTON =================
                if (_featureFlags['daily_grind_enabled'] == true)
                InkWell(
                  onTap: () async {
                    bool isPremium = await _checkGlobalPremiumAccess();

                    if (!isPremium) {
                       _showPaywallDialog();
                       return;
                    }
                    await quiz.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => quiz.QuizScreen(isMockExam: false, isDailyGrind: true))).then((_) => _loadPausedState());
                  },
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: Colors.green.shade600, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: Colors.green.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))]),
                    child: Row(
                      children: [
                        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.autorenew_rounded, color: Colors.white, size: 32)),
                        const SizedBox(width: 20),
                        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Daily Grind', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                          SizedBox(height: 4),
                          Text('Spaced repetition review', style: TextStyle(color: Colors.white70, fontSize: 14)),
                        ])),
                        const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 20)
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ================= MOCK EXAM BUTTONS =================
                if (_featureFlags['mock_exam_enabled'] == true)
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          bool isPremium = await _checkGlobalPremiumAccess();
                          if (!isPremium) {
                             _showPaywallDialog();
                             return;
                          }
                          await quiz.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => quiz.QuizScreen(isMockExam: true, isGlobalMock: true))).then((_) => _loadPausedState());
                        },
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(color: const Color(0xFF007AFF), borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: const Color(0xFF007AFF).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))]),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 28)),
                              const SizedBox(height: 16),
                              const Text('Take Mock', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                              const SizedBox(height: 4),
                              const Text('100 questions', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          bool isPremium = await _checkGlobalPremiumAccess();
                          if (!isPremium) {
                             _showPaywallDialog();
                             return;
                          }
                          final prefs = await SharedPreferences.getInstance();
                          final mockDataStr = prefs.getString('last_mock_results');
                          if (mockDataStr == null) {
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No previous mock exam found! Take one first.'), backgroundColor: Colors.orange));
                            return;
                          }
                          try {
                            final mockData = jsonDecode(mockDataStr);
                            final List<dynamic> wrongQList = mockData['wrongQuestions'] ?? [];
                            if (wrongQList.isEmpty) {
                              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You got all questions right in your last mock! 🎉'), backgroundColor: Colors.green));
                              return;
                            }
                            List<Map<String, dynamic>> wrongQuestions = List<Map<String, dynamic>>.from(wrongQList);
                            await quiz.loadLibrary(); 
                            if(context.mounted) {
                              Navigator.push(context, MaterialPageRoute(builder: (context) => quiz.QuizScreen(isMockExam: false, isReviewMode: true, preloadedQuestions: wrongQuestions, bookTitle: 'Mock Review', chapterTitle: 'Last Mock Exam Errors')));
                            }
                          } catch (e) {
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error loading previous mock data.'), backgroundColor: Colors.red));
                          }
                        },
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(color: Colors.deepPurple.shade500, borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: Colors.deepPurple.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))]),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.history_rounded, color: Colors.white, size: 28)),
                              const SizedBox(height: 16),
                              const Text('Review Last', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                              const SizedBox(height: 4),
                              const Text('Wrong answers', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ================= MUST DO MCQs BUTTON =================
                InkWell(
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const MustDoTopicsScreen()));
                  },
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: Colors.redAccent.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))]),
                    child: Row(
                      children: [
                        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.whatshot_rounded, color: Colors.white, size: 32)),
                        const SizedBox(width: 20),
                        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Must Do MCQs', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                          SizedBox(height: 4),
                          Text('Curated high-yield difficult topics', style: TextStyle(color: Colors.white70, fontSize: 14)),
                        ])),
                        const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 20)
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ================= NOTEBOOK BUTTON =================
                if (_featureFlags['notebook_enabled'] == true)
                InkWell(
                  onTap: () async { await notebook.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => notebook.NotebookScreen())).then((_) => _loadPausedState()); },
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: Colors.orange.shade500, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))]),
                    child: Row(
                      children: [
                        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 32)),
                        const SizedBox(width: 20),
                        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('My Notebook', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                          SizedBox(height: 4),
                          Text('Read or quiz your bookmarked questions', style: TextStyle(color: Colors.white70, fontSize: 14)),
                        ])),
                        const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 20)
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 36),

                if (_pausedChapters.isNotEmpty) ...[
                  Text('CONTINUE STUDYING', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey.shade500, letterSpacing: 1.2)),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 90,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pausedChapters.length,
                      itemBuilder: (context, index) {
                        String rawKey = _pausedChapters.elementAt(index);
                        List<String> parts = rawKey.split('_'); 
                        if (parts.length < 3) return const SizedBox();
                        String book = parts[1];
                        String chapter = parts.sublist(2).join('_');

                        return Stack(
                          children: [
                            Container(
                              margin: const EdgeInsets.only(right: 16),
                              width: 240,
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(20), 
                                border: Border.all(color: Colors.orange.shade200, width: 2)
                              ),
                              child: InkWell(
                                onTap: () async { await quiz.loadLibrary(); if(context.mounted) Navigator.push(context, MaterialPageRoute(builder: (context) => quiz.QuizScreen(bookTitle: book, chapterTitle: chapter, isMockExam: false))).then((_) => _loadPausedState()); },
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Row(
                                    children: [
                                      Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.pause_rounded, color: Colors.orange.shade700)),
                                      const SizedBox(width: 12),
                                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                                        Text(book, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text(chapter, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: -0.3)),
                                      ])),
                                      const SizedBox(width: 24), // Space for close button
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 16,
                              child: IconButton(
                                icon: const Icon(Icons.cancel_rounded, color: Colors.grey, size: 22),
                                onPressed: () async {
                                  final prefs = await SharedPreferences.getInstance();
                                  await prefs.remove(rawKey);
                                  _loadPausedState();
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 36),
                ],

                Text('LIBRARY', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey.shade500, letterSpacing: 1.2)),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 5 : MediaQuery.of(context).size.width > 800 ? 4 : MediaQuery.of(context).size.width > 600 ? 3 : 2, 
                    crossAxisSpacing: 16, 
                    mainAxisSpacing: 16, 
                    childAspectRatio: 0.85
                  ),
                  itemCount: bookData.length,
                  itemBuilder: (context, index) {
                    final book = bookData[index];
                    return InkWell(
                      onTap: () => _openChapterMenu(context, book),
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Theme.of(context).cardColor, Theme.of(context).cardColor.withOpacity(0.8)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24), 
                          boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1), width: 1),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.15), borderRadius: BorderRadius.circular(16)), child: Icon(Icons.menu_book_rounded, color: Theme.of(context).primaryColor, size: 28)),
                              const Spacer(),
                              Text(book['bookTitle'], style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 16, height: 1.2, letterSpacing: -0.5)),
                              const SizedBox(height: 6),
                              Text('${(book['chapters'] as List).length} Chapters', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontSize: 13, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ],
  );
}
}

// ================= THE GLOBAL SEARCH ENGINE =================
class GlobalSearchDelegate extends SearchDelegate {
  static List<Map<String, dynamic>> _allQuestions = [];
  static bool _isLoaded = false;

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        hintStyle: TextStyle(fontSize: 18),
      ),
    );
  }

  Future<void> _loadAllQuestions() async {
    if (_isLoaded) return;
    List<Map<String, dynamic>> temp = [];
    try {
      // Optmized Search: Use local cache instead of Firestore
      for (var book in bookData) {
        final cached = CacheService.getCachedQuestions(book['folder']);
        if (cached.isNotEmpty) {
           temp.addAll(cached);
        }
      }
      _allQuestions = temp;
      _isLoaded = true;
    } catch (e) {
      debugPrint('Search load error: $e');
    }
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(icon: const Icon(Icons.clear_rounded), onPressed: () => query = ''),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded), onPressed: () => close(context, null));
  }

  @override
  Widget buildResults(BuildContext context) => _buildBody(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildBody(context);

  Widget _buildBody(BuildContext context) {
    if (query.trim().isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_rounded, size: 64, color: Colors.grey.withOpacity(0.5)),
            const SizedBox(height: 16),
            Text('Search across 3,600+ questions', style: TextStyle(color: Colors.grey.withOpacity(0.7), fontSize: 16)),
          ],
        ),
      );
    }

    return FutureBuilder(
      future: _loadAllQuestions(),
      builder: (context, snapshot) {
        if (!_isLoaded) return const Center(child: CircularProgressIndicator());

        final lowerQuery = query.toLowerCase().trim();
        var results = _allQuestions.where((q) {
          String qText = (q['question'] ?? '').toString().toLowerCase();
          String exp = (q['explanation'] ?? '').toString().toLowerCase();
          return qText.contains(lowerQuery) || exp.contains(lowerQuery);
        }).toList();

        if (results.isEmpty) {
           return Center(child: Text('No results found for "$query"', style: const TextStyle(fontSize: 16, color: Colors.grey)));
        }

        return ListView.builder(
          itemCount: results.length,
          itemBuilder: (context, index) {
            var q = results[index];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              title: Text(q['question'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(q['chapterSource'] ?? 'Unknown Chapter', style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
              onTap: () async {
                await quiz.loadLibrary();
                if (context.mounted) {
                  Navigator.push(context, MaterialPageRoute(
                    builder: (context) => quiz.QuizScreen(
                      isMockExam: false,
                      preloadedQuestions: [q], 
                      bookTitle: q['chapterSource'] ?? 'Search Result',
                      chapterTitle: 'Search Result',
                    ),
                  ));
                }
              },
            );
          },
        );
      },
    );
  }
}