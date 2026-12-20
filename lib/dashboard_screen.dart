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
import 'cache_service.dart';
import 'quiz/quiz_helpers.dart';
import 'settings_screen.dart';
import 'must_do_topics_screen.dart';
import 'study_home.dart';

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
    
    if (!mounted) return;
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
                          final volumeId = book['folder'] as String;
                          final questions = await CacheService.fetchBookQuestions(
                            volumeId,
                            source: Source.server,
                          );
                          if (questions.isEmpty) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('This book has no questions to download.'),
                                ),
                              );
                            }
                            return;
                          }
                          await CacheService.saveQuestions(volumeId, questions);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Book downloaded.'),
                                backgroundColor: Colors.green,
                              ),
                            );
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
                      onTap: () {
                        Navigator.of(context).pop();
                        _openQuiz(book: book['folder'] as String, chapter: chapterName);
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final studying = _selectedIndex == 0;

    return Scaffold(
      appBar: studying
          ? AppBar(
              title: Row(
                children: [
                  Icon(Icons.monitor_heart_outlined, color: colors.primary),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('Anesthesia Crash Course', overflow: TextOverflow.ellipsis)),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Study analytics',
                  icon: const Icon(Icons.insights_outlined),
                  onPressed: () async {
                    await analytics.loadLibrary();
                    if (!context.mounted) return;
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => analytics.AnalyticsScreen()));
                  },
                ),
              ],
            )
          : null,
      body: studying
          ? (_isLoading
              ? const Center(child: CircularProgressIndicator())
              : _buildHomeTab(context))
          : const SettingsScreen(),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (user?.isAnonymous ?? false)
            Material(
              color: colors.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.person_outline, color: colors.onPrimaryContainer, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Guest session', style: TextStyle(color: colors.onPrimaryContainer))),
                    TextButton(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                        if (!context.mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (_) => false,
                        );
                      },
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ),
            ),
          NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) async {
              switch (index) {
                case 1:
                  if (_featureFlags['search_enabled'] == true) {
                    await showSearch(context: context, delegate: GlobalSearchDelegate());
                  } else {
                    _notice('Search is currently unavailable.');
                  }
                case 2:
                  await planner.loadLibrary();
                  if (!context.mounted) return;
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => planner.PlannerScreen()));
                default:
                  setState(() => _selectedIndex = index);
                  if (index == 0) {
                    unawaited(_loadPausedState());
                    unawaited(_checkForUpdate());
                  }
              }
            },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), label: 'Study'),
              NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Planner'),
              NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
            ],
          ),
        ],
      ),
    );
  }

  void _notice(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openQuiz({
    bool mock = false,
    bool daily = false,
    String? book,
    String? chapter,
  }) async {
    if (!await _checkGlobalPremiumAccess()) {
      if (mounted) _showPaywallDialog();
      return;
    }
    await quiz.loadLibrary();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => quiz.QuizScreen(
      isMockExam: mock,
      isGlobalMock: mock,
      isDailyGrind: daily,
      bookTitle: book,
      chapterTitle: chapter,
    )));
    if (mounted) await _loadPausedState();
  }

  Future<void> _reviewMock() async {
    if (!await _checkGlobalPremiumAccess()) {
      if (mounted) _showPaywallDialog();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('last_mock_results');
    if (raw == null) {
      _notice('Take a mock exam to start a review.');
      return;
    }
    try {
      final results = jsonDecode(raw) as Map<String, dynamic>;
      final questions = (results['wrongQuestions'] as List? ?? []).cast<Map<String, dynamic>>();
      if (questions.isEmpty) {
        _notice('You had no incorrect answers in your last mock.');
        return;
      }
      await quiz.loadLibrary();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => quiz.QuizScreen(
        isMockExam: false,
        isReviewMode: true,
        preloadedQuestions: questions,
        bookTitle: 'Mock Review',
        chapterTitle: 'Last Mock Exam Errors',
      )));
    } catch (error) {
      _notice('Previous mock results could not be opened.');
    }
  }

  List<StudyEntry> _savedSessions() {
    final result = <StudyEntry>[];
    for (final key in _pausedChapters) {
      final matches = bookData.where((book) => key.startsWith('progress_${book['folder']}_')).toList()
        ..sort((a, b) => (b['folder'] as String).length.compareTo((a['folder'] as String).length));
      final fallback = key.substring('progress_'.length).split('_');
      if (matches.isEmpty && fallback.length < 2) continue;
      final volume = matches.isEmpty ? fallback.first : matches.first['folder'] as String;
      final chapter = key.substring('progress_${volume}_'.length);
      if (chapter.isEmpty) continue;
      result.add(StudyEntry(
        title: chapter,
        detail: matches.isEmpty ? volume : matches.first['bookTitle'] as String,
        icon: Icons.play_arrow_rounded,
        onTap: () => _openQuiz(book: volume, chapter: chapter),
        onRemove: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(key);
          if (mounted) await _loadPausedState();
        },
      ));
    }
    return result;
  }

  Widget _buildHomeTab(BuildContext context) {
    final daily = StudyEntry(
      title: 'Daily review',
      detail: 'Revisit questions with spaced repetition.',
      icon: Icons.refresh_rounded,
      onTap: () => _openQuiz(daily: true),
    );
    final mock = StudyEntry(
      title: 'Start a mock exam',
      detail: 'Practice with a timed 100-question exam.',
      icon: Icons.timer_outlined,
      onTap: () => _openQuiz(mock: true),
    );
    final topics = StudyEntry(
      title: 'High-yield topics',
      detail: 'Study focused question sets by topic.',
      icon: Icons.layers_outlined,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MustDoTopicsScreen()),
      ),
    );
    final showMock = _featureFlags['mock_exam_enabled'] == true;
    final showDaily = _featureFlags['daily_grind_enabled'] == true;
    return StudyHome(
      focus: showDaily ? daily : (showMock ? mock : topics),
      sessions: _savedSessions(),
      books: [
        for (final book in bookData)
          StudyEntry(
            title: book['bookTitle'] as String,
            detail: (book['chapters'] as List).length == 1 ? '1 chapter' : '${(book['chapters'] as List).length} chapters',
            icon: Icons.menu_book_outlined,
            onTap: () => _openChapterMenu(context, book),
          ),
      ],
      practice: [
        if (showDaily && showMock) mock,
        if (showMock)
          StudyEntry(
            title: 'Review last mock',
            detail: 'Retry questions you missed.',
            icon: Icons.history_rounded,
            onTap: _reviewMock,
          ),
        if (showDaily || showMock) topics,
        if (_featureFlags['notebook_enabled'] == true)
          StudyEntry(
            title: 'Saved questions',
            detail: 'Open your notebook and bookmarks.',
            icon: Icons.bookmark_outline_rounded,
            onTap: () async {
              await notebook.loadLibrary();
              if (!context.mounted) return;
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => notebook.NotebookScreen()));
              if (mounted) await _loadPausedState();
            },
          ),
      ],
      onRefresh: _loadPausedState,
      notice: Column(
        children: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('global_announcements')
                .orderBy('timestamp', descending: true).limit(1).snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs;
              if (docs == null || docs.isEmpty) return const SizedBox.shrink();
              final data = docs.first.data();
              final start = data['scheduledStart'] as Timestamp?;
              final end = data['scheduledExpiry'] as Timestamp?;
              final now = DateTime.now();
              final message = data['message'] as String? ?? '';
              if (data['isActive'] == false || message.isEmpty ||
                  (start != null && now.isBefore(start.toDate())) ||
                  (end != null && now.isAfter(end.toDate()))) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(child: ListTile(leading: const Icon(Icons.campaign_outlined), title: Text(message))),
              );
            },
          ),
          if (_updateAvailable)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Question bank update available'),
                  trailing: TextButton(onPressed: () => setState(() => _selectedIndex = 3), child: const Text('Update')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ================= THE GLOBAL SEARCH ENGINE =================
class GlobalSearchDelegate extends SearchDelegate {
  List<Map<String, dynamic>> _allQuestions = [];
  bool _isLoaded = false;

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
           temp.addAll(cached.where((q) => !QuizHelpers.pendingReview(q)));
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
            Text('Search the question bank', style: TextStyle(color: Colors.grey.withOpacity(0.7), fontSize: 16)),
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