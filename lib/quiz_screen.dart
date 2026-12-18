import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cache_service.dart';
import 'library_config.dart';
import 'quiz/quiz_helpers.dart';
import 'quiz/quiz_widgets.dart';
import 'quiz/quiz_dialogs.dart';
import 'quiz/ai_tutor_service.dart';
import 'quiz/exam_results_screen.dart';

export 'quiz/exam_results_screen.dart';

class QuizScreen extends StatefulWidget {
  final String? bookTitle;
  final String? chapterTitle;
  final bool isMockExam;
  final bool isGlobalMock;
  final bool isReviewMode;
  final bool isDailyGrind;
  final List<Map<String, dynamic>>? preloadedQuestions;
  final List<String>? topicKeywords;

  const QuizScreen({
    super.key,
    this.bookTitle,
    this.chapterTitle,
    required this.isMockExam,
    this.isGlobalMock = false,
    this.isReviewMode = false,
    this.isDailyGrind = false,
    this.preloadedQuestions,
    this.topicKeywords,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List<Map<String, dynamic>> _questions = [];
  int _currentIndex = 0;
  bool _isLoading = true;

  late PageController _pageController;
  final Map<int, String?> _selectedOptions = {};
  final Map<int, bool> _hasAnsweredMap = {};

  int _score = 0;
  final List<Map<String, dynamic>> _examSummary = [];
  Set<String> _flaggedQuestionTexts = {};
  final Set<int> _skippedOnce = {};
  bool _isSecondPass = false;

  Timer? _examTimer;
  final ValueNotifier<int> _remainingSecondsNotifier = ValueNotifier(6000); // 100 minutes

  String get _progressKey => 'progress_${widget.bookTitle}_${widget.chapterTitle}';

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _initializeData();
    if (widget.isMockExam) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _examTimer?.cancel();
    _remainingSecondsNotifier.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _examTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSecondsNotifier.value > 0) {
        _remainingSecondsNotifier.value--;
      } else {
        timer.cancel();
        _showResults();
      }
    });
  }

  Future<void> _initializeData() async {
    await _fetchFlaggedQuestions();
    await _fetchQuestions();
  }

  Future<void> _fetchFlaggedQuestions() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('flagged_questions')
        .get();
    if (mounted) {
      setState(() {
        _flaggedQuestionTexts = snap.docs.map((doc) => doc['question'].toString()).toSet();
      });
    }
  }

  Future<void> _fetchQuestions() async {
    try {
      List<Map<String, dynamic>> loadedQuestions = [];
      final user = FirebaseAuth.instance.currentUser;

      if (widget.preloadedQuestions != null) {
        loadedQuestions = widget.preloadedQuestions!;
      } else if (widget.isDailyGrind && user != null) {
        var query = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('spaced_repetition')
            .where('nextReviewDate', isLessThanOrEqualTo: Timestamp.now());
        var snap = await query.get();
        loadedQuestions = snap.docs.map((doc) => doc.data()).toList();

        if (loadedQuestions.length < 30) {
          int needed = 30 - loadedQuestions.length;
          List<Map<String, dynamic>> randomPool = [];
          List<Map<String, dynamic>> uncachedBooks = [];

          for (var book in bookData) {
            final cached = CacheService.getCachedQuestions(book['folder']);
            if (cached.isNotEmpty) {
              randomPool.addAll(cached);
            } else {
              uncachedBooks.add(book);
            }
          }

          // If user has NO cached books at all, fetch exactly ONE random book to fill the pool
          if (randomPool.isEmpty && uncachedBooks.isNotEmpty) {
            uncachedBooks.shuffle();
            var randomBook = uncachedBooks.first;
            var bookSnap = await FirebaseFirestore.instance
                .collection('mcq_volumes')
                .doc(randomBook['folder'])
                .collection('questions')
                .get();
            var docs = bookSnap.docs.map((d) {
              var m = d.data();
              m['id'] = d.id;
              m['volumeId'] = randomBook['folder'];
              return m;
            }).toList();
            randomPool.addAll(docs);
            CacheService.saveQuestions(randomBook['folder'], docs);
          }

          randomPool.shuffle();
          if (randomPool.length > needed) randomPool = randomPool.sublist(0, needed);
          loadedQuestions.addAll(randomPool);
        }
      } else if (widget.isReviewMode && user != null) {
        var query = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('flagged_questions');
        var snap = await query.get();
        loadedQuestions = snap.docs.map((doc) => doc.data()).toList();
      } else if (widget.isGlobalMock) {
        List<Map<String, dynamic>> uncachedBooks = [];
        for (var book in bookData) {
          final cached = CacheService.getCachedQuestions(book['folder']);
          if (cached.isNotEmpty) {
            loadedQuestions.addAll(cached);
          } else {
            uncachedBooks.add(book);
          }
        }

        if (loadedQuestions.isEmpty && uncachedBooks.isNotEmpty) {
          uncachedBooks.shuffle();
          var booksToFetch = uncachedBooks.take(2);
          for (var b in booksToFetch) {
            var snap = await FirebaseFirestore.instance
                .collection('mcq_volumes')
                .doc(b['folder'])
                .collection('questions')
                .get();
            var qDocs = snap.docs.map((doc) {
              var d = doc.data();
              d['id'] = doc.id;
              d['volumeId'] = b['folder'];
              return d;
            }).toList();
            loadedQuestions.addAll(qDocs);
            CacheService.saveQuestions(b['folder'], qDocs);
          }
        }
      } else if (widget.topicKeywords != null && widget.topicKeywords!.isNotEmpty) {
        List<Map<String, dynamic>> allCached = [];
        for (var b in bookData) {
          allCached.addAll(CacheService.getCachedQuestions(b['folder']));
        }

        if (allCached.isEmpty) {
          throw Exception(
              'Offline Database Required!\n\nPlease go to Settings -> Download Database first to use the "Must Do MCQs" feature. We need the local database to search across thousands of questions instantly.');
        }

        loadedQuestions = allCached.where((q) {
          final questionText = q['question']?.toString().toLowerCase() ?? '';
          final expText = q['explanation']?.toString().toLowerCase() ?? '';

          for (String kw in widget.topicKeywords!) {
            if (questionText.contains(kw.toLowerCase()) || expText.contains(kw.toLowerCase())) {
              return true;
            }
          }
          return false;
        }).toList();
      } else if (widget.bookTitle != null) {
        final cached = CacheService.getCachedQuestions(widget.bookTitle!);
        if (cached.isNotEmpty) {
          loadedQuestions = cached;
        } else {
          var collectionRef = FirebaseFirestore.instance
              .collection('mcq_volumes')
              .doc(widget.bookTitle)
              .collection('questions');
          var snap = await collectionRef.get();
          loadedQuestions = snap.docs.map((doc) {
            var d = doc.data();
            d['id'] = doc.id;
            d['volumeId'] = widget.bookTitle;
            return d;
          }).toList();
          CacheService.saveQuestions(widget.bookTitle!, loadedQuestions);
        }

        if (widget.chapterTitle != null && widget.chapterTitle != 'All Chapters') {
          loadedQuestions = loadedQuestions.where((q) {
            String sourceStr = q['chapterSource']?.toString().toLowerCase().trim() ?? '';
            String targetStr = widget.chapterTitle!.toLowerCase().trim();

            if (sourceStr == targetStr) return true;

            String normSource = sourceStr.replaceAll(RegExp(r'^chapter\s*0?'), '').trim();
            String normTarget = targetStr.replaceAll(RegExp(r'^chapter\s*0?'), '').trim();

            if (normSource == normTarget) return true;

            if (sourceStr.isNotEmpty &&
                RegExp(r'^\d+$').hasMatch(sourceStr) &&
                normTarget == sourceStr) return true;
            if (targetStr.isNotEmpty &&
                RegExp(r'^\d+$').hasMatch(targetStr) &&
                normSource == targetStr) return true;

            return false;
          }).toList();
        }
      }

      if (widget.isMockExam || widget.isReviewMode || widget.isDailyGrind) {
        loadedQuestions.shuffle();
        if (loadedQuestions.length > 100) loadedQuestions = loadedQuestions.sublist(0, 100);
      } else {
        loadedQuestions.sort((a, b) {
          int numA = int.tryParse(a['masterQuestionNumber']?.toString() ?? '0') ?? 0;
          int numB = int.tryParse(b['masterQuestionNumber']?.toString() ?? '0') ?? 0;
          return numA.compareTo(numB);
        });
      }

      for (var q in loadedQuestions) {
        if (!q.containsKey('question') && q.containsKey('q')) {
          q['question'] = q['q'];
        }
      }

      if (!widget.isMockExam && !widget.isReviewMode) {
        final prefs = await SharedPreferences.getInstance();
        int savedIndex = prefs.getInt(_progressKey) ?? 0;
        if (savedIndex < loadedQuestions.length) {
          _currentIndex = savedIndex;
          _pageController = PageController(initialPage: _currentIndex);
        }
      }

      if (mounted) {
        setState(() {
          _questions = loadedQuestions;
          _isLoading = false;
        });
      }
    } catch (e, st) {
      debugPrint('Error loading questions: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 5),
        ));
        setState(() => _isLoading = false);
      }
    }
  }

  void _handleOptionTap(String option, int index, String correctAnswer) {
    if ((_hasAnsweredMap[index] ?? false) && !widget.isMockExam) return;

    setState(() {
      _selectedOptions[index] = option;
      if (!widget.isMockExam) _hasAnsweredMap[index] = true;
    });

    final isCorrect = QuizHelpers.isAnswerCorrect(option, correctAnswer);
    if (!widget.isMockExam) {
      if (isCorrect) {
        HapticFeedback.lightImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _saveAndPause({bool showSnackbar = true}) async {
    if (!widget.isMockExam && !widget.isReviewMode) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_progressKey, _currentIndex);
    }
    if (mounted) {
      if (showSnackbar && !widget.isReviewMode) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Progress Auto-Saved!'),
          backgroundColor: Color(0xFF007AFF),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ));
      }
      Navigator.pop(context);
    }
  }

  void _toggleFlag() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _questions.isEmpty) return;
    final currentQ = _questions[_currentIndex];
    final qText = currentQ['question'].toString();

    bool isCurrentlyFlagged = _flaggedQuestionTexts.contains(qText);

    if (!isCurrentlyFlagged) {
      setState(() => _flaggedQuestionTexts.add(qText));
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('flagged_questions')
          .add(currentQ);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Saved to Review Bank 📚'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    } else {
      setState(() => _flaggedQuestionTexts.remove(qText));
      final query = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('flagged_questions')
          .where('question', isEqualTo: qText)
          .get();
      for (var doc in query.docs) {
        await doc.reference.delete();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Removed from Review Bank 🗑️'),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    }
  }

  void _skipMockQuestion(int pageIndex) {
    setState(() => _skippedOnce.add(pageIndex));
    if (_currentIndex < _questions.length - 1) {
      _pageController.nextPage(
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      _nextQuestion();
    }
  }

  void _nextQuestion() {
    if (widget.isMockExam && _isSecondPass) {
      List<int> remaining =
          _skippedOnce.where((i) => _selectedOptions[i] == null).toList()..sort();
      if (remaining.isNotEmpty) {
        _pageController.jumpToPage(remaining.first);
      } else {
        _showResults();
      }
    } else if (_currentIndex < _questions.length - 1) {
      _pageController.nextPage(
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else if (widget.isMockExam && _skippedOnce.isNotEmpty) {
      List<int> unanswered =
          _skippedOnce.where((i) => _selectedOptions[i] == null).toList()..sort();
      if (unanswered.isNotEmpty) {
        setState(() => _isSecondPass = true);
        _pageController.jumpToPage(unanswered.first);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '${unanswered.length} skipped question${unanswered.length > 1 ? 's' : ''} \u2014 answer them now!'),
            backgroundColor: Colors.orange.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ));
        }
      } else {
        _showResults();
      }
    } else {
      _showResults();
    }
  }

  void _updateSpacedRepetitionBatch(WriteBatch batch, Map<String, dynamic> q,
      bool isCorrect, QuerySnapshot snap, DocumentReference userRef) {
    String qText = q['question'].toString();
    var ref = userRef.collection('spaced_repetition');

    if (widget.isDailyGrind) {
      if (snap.docs.isNotEmpty) {
        var doc =
            snap.docs.firstWhere((d) => d['question'] == qText, orElse: () => snap.docs.first);
        if (doc['question'] == qText) {
          int interval = (doc.data() as Map<String, dynamic>)['interval'] ?? 1;
          if (isCorrect) {
            int nextInterval = interval == 1 ? 3 : (interval == 3 ? 7 : (interval == 7 ? 14 : 30));
            batch.update(doc.reference, {
              'interval': nextInterval,
              'nextReviewDate':
                  Timestamp.fromDate(DateTime.now().add(Duration(days: nextInterval))),
            });
          } else {
            batch.update(doc.reference, {
              'interval': 1,
              'nextReviewDate':
                  Timestamp.fromDate(DateTime.now().add(const Duration(days: 1))),
            });
          }
        }
      }
    } else if (!isCorrect && !widget.isMockExam && !widget.isReviewMode) {
      bool exists = snap.docs.any((d) => d['question'] == qText);
      if (!exists) {
        Map<String, dynamic> srQuestion = Map.from(q);
        srQuestion['interval'] = 1;
        srQuestion['nextReviewDate'] =
            Timestamp.fromDate(DateTime.now().add(const Duration(days: 1)));
        batch.set(ref.doc(), srQuestion);
      }
    }
  }

  Future<void> _saveResultsToFirebase() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && _questions.isNotEmpty && !widget.isReviewMode) {
      String examType = widget.isGlobalMock
          ? 'Grand Mock Examination'
          : widget.isDailyGrind
              ? 'Daily Grind Review'
              : '${widget.bookTitle} - ${widget.chapterTitle ?? "Full"}';
      double percentage = (_score / _questions.length) * 100;

      final batch = FirebaseFirestore.instance.batch();
      final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);

      batch.set(userRef.collection('exam_history').doc(), {
        'timestamp': FieldValue.serverTimestamp(),
        'examType': examType,
        'score': _score,
        'total': _questions.length,
        'percentage': percentage,
        'isMock': widget.isMockExam,
      });

      if (!widget.isMockExam &&
          !widget.isDailyGrind &&
          widget.bookTitle != null &&
          widget.chapterTitle != null) {
        String chapterId = '${widget.bookTitle}_${widget.chapterTitle}';
        batch.set(userRef, {
          'completed_chapters': FieldValue.arrayUnion([chapterId])
        }, SetOptions(merge: true));
      }

      var srRef = userRef.collection('spaced_repetition');
      QuerySnapshot srSnap;
      if (widget.isDailyGrind) {
        srSnap =
            await srRef.where('nextReviewDate', isLessThanOrEqualTo: Timestamp.now()).get();
      } else {
        List<String> answeredQuestions = [];
        for (int i = 0; i < _questions.length; i++) {
          if (_selectedOptions[i] != null) {
            answeredQuestions.add(_questions[i]['question'].toString());
          }
        }
        if (answeredQuestions.isNotEmpty && answeredQuestions.length <= 10) {
          srSnap = await srRef.where('question', whereIn: answeredQuestions).get();
        } else {
          srSnap = await srRef.get();
        }
      }

      for (int i = 0; i < _questions.length; i++) {
        final q = _questions[i];
        List<String> opts = QuizHelpers.extractOptions(q);
        final correctAns = QuizHelpers.getFullCorrectAnswer(q, opts);
        final userAns = _selectedOptions[i];

        if (userAns != null) {
          bool isCorrect = QuizHelpers.isAnswerCorrect(userAns, correctAns);
          _updateSpacedRepetitionBatch(batch, q, isCorrect, srSnap, userRef);
        }
      }

      await batch.commit();
    }
  }

  void _showResults() async {
    _score = 0;
    _examSummary.clear();
    List<Map<String, dynamic>> wrongQuestions = [];

    for (int i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      List<String> opts = QuizHelpers.extractOptions(q);
      final correctAns = QuizHelpers.getFullCorrectAnswer(q, opts);
      final userAns = _selectedOptions[i];

      bool isCorrect = false;
      if (userAns != null && QuizHelpers.isAnswerCorrect(userAns, correctAns)) {
        isCorrect = true;
        _score++;
      }

      if (widget.isMockExam ||
          widget.isReviewMode ||
          widget.isDailyGrind ||
          i == _questions.length - 1) {
        _examSummary.add({
          'question': q['question']?.toString() ?? 'Unknown Question',
          'userAnswer': userAns ?? 'Skipped',
          'correctAnswer': correctAns,
          'explanation': q['explanation']?.toString(),
          'correctFeedback': q['correctFeedback']?.toString(),
          'options': opts,
          'isCorrect': isCorrect,
        });
      }

      if (widget.isMockExam && !isCorrect) {
        wrongQuestions.add(Map<String, dynamic>.from(q));
      }
    }

    if (widget.isMockExam) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final mockData = jsonEncode({
          'score': _score,
          'total': _questions.length,
          'date': DateTime.now().toIso8601String(),
          'wrongQuestions': wrongQuestions,
        });
        await prefs.setString('last_mock_results', mockData);
      } catch (e) {
        debugPrint('Error saving mock results locally: $e');
      }
    }

    if (!widget.isMockExam && !widget.isReviewMode) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_progressKey);
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    await _saveResultsToFirebase();

    if (mounted) {
      Navigator.pop(context); // pop loading spinner
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => ExamResultsScreen(
            score: _score,
            total: _questions.length,
            summary: _examSummary,
            isMock: widget.isMockExam,
            isReviewMode: widget.isReviewMode,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Quiz Engine')),
        body: const Center(child: Text('No questions found.')),
      );
    }

    final currentQ = _questions[_currentIndex];
    bool isCurrentlyFlagged =
        _flaggedQuestionTexts.contains(currentQ['question'].toString());

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        _saveAndPause(showSnackbar: true);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Row(
            children: [
              Expanded(
                child: Text(
                  widget.isMockExam
                      ? (_isSecondPass
                          ? 'Skipped: Q${_currentIndex + 1}/${_questions.length}'
                          : 'Mock Exam: Q${_currentIndex + 1}/${_questions.length}')
                      : widget.isReviewMode
                          ? 'Review Bank: Q${_currentIndex + 1}/${_questions.length}'
                          : 'Study: Q${_currentIndex + 1}/${_questions.length}',
                ),
              ),
              if (widget.isMockExam)
                QuizTimerBadge(remainingSecondsNotifier: _remainingSecondsNotifier),
            ],
          ),
          actions: [
            if (widget.isMockExam)
              IconButton(
                icon: const Icon(Icons.check_circle_outline, color: Colors.green, size: 28),
                tooltip: 'Submit Exam Early',
                onPressed: () => QuizDialogs.showEarlySubmitDialog(
                  context: context,
                  onConfirmSubmit: _showResults,
                ),
              ),
            IconButton(
              icon: Icon(
                isCurrentlyFlagged ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: isCurrentlyFlagged ? Colors.orange.shade700 : Colors.grey.shade400,
                size: 28,
              ),
              tooltip: 'Flag for Review',
              onPressed: _toggleFlag,
            ),
            if (!widget.isMockExam && !widget.isReviewMode)
              IconButton(
                icon: const Icon(Icons.restart_alt_rounded),
                tooltip: 'Start Chapter Over',
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.remove(_progressKey);
                  setState(() {
                    _pageController.jumpToPage(0);
                    _selectedOptions.clear();
                    _hasAnsweredMap.clear();
                  });
                },
              ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4.0),
            child: LinearProgressIndicator(
              value: _questions.isNotEmpty ? (_currentIndex + 1) / _questions.length : 0,
              backgroundColor: Colors.grey.withOpacity(0.2),
              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
            ),
          ),
        ),
        body: PageView.builder(
          controller: _pageController,
          physics: const BouncingScrollPhysics(),
          onPageChanged: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          itemCount: _questions.length,
          itemBuilder: (context, pageIndex) {
            final q = _questions[pageIndex];
            List<String> qOptions = QuizHelpers.extractOptions(q);
            final correctAns = QuizHelpers.getFullCorrectAnswer(q, qOptions);
            String? selectedOpt = _selectedOptions[pageIndex];
            bool hasAns = _hasAnsweredMap[pageIndex] ?? false;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      q['chapterSource']?.toString() ?? 'Global Pool',
                      style: TextStyle(
                        color: Theme.of(context).primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (q['imageUrl'] != null && q['imageUrl'].toString().isNotEmpty)
                    QuizImagePreview(imageUrl: q['imageUrl'].toString()),

                  Card(
                    elevation: 0,
                    color: Theme.of(context).cardColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        q['question']?.toString() ?? 'Error loading question text.',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  ...qOptions.map((option) {
                    final bool isCorrect = QuizHelpers.isAnswerCorrect(option, correctAns);
                    final bool isSelected = selectedOpt == option;

                    return QuizOptionCard(
                      option: option,
                      isSelected: isSelected,
                      hasAnswered: hasAns,
                      isMockExam: widget.isMockExam,
                      isCorrect: isCorrect,
                      onTap: () => _handleOptionTap(option, pageIndex, correctAns),
                    );
                  }),

                  const SizedBox(height: 20),

                  if (hasAns && !widget.isMockExam) ...[
                    QuizExplanationCard(
                      explanation: q['explanation']?.toString() ?? '',
                      onAskAi: () => AiTutorService.askAiTutor(
                        context: context,
                        currentQ: q,
                      ),
                      onReport: () => QuizDialogs.showErrorReportDialog(
                        context: context,
                        currentQ: q,
                        bookTitle: widget.bookTitle,
                        chapterTitle: widget.chapterTitle,
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  Builder(builder: (context) {
                    bool canSkip = !hasAns &&
                        selectedOpt == null &&
                        (!widget.isMockExam ||
                            (!_isSecondPass && !_skippedOnce.contains(pageIndex)));
                    String nextButtonText;
                    if (widget.isMockExam && _isSecondPass) {
                      List<int> remaining = _skippedOnce
                          .where((i) => _selectedOptions[i] == null && i != pageIndex)
                          .toList();
                      nextButtonText = remaining.isEmpty ? 'Finish Exam' : 'Next Question';
                    } else if (pageIndex == _questions.length - 1) {
                      nextButtonText = widget.isMockExam ? 'Finish Exam' : 'Finish Chapter';
                    } else {
                      nextButtonText = 'Next Question';
                    }

                    return Row(
                      children: [
                        if (canSkip)
                          Expanded(
                            flex: 1,
                            child: SizedBox(
                              height: 56,
                              child: OutlinedButton(
                                onPressed: widget.isMockExam
                                    ? () => _skipMockQuestion(pageIndex)
                                    : _nextQuestion,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: widget.isMockExam
                                      ? Colors.orange.shade400
                                      : Colors.grey.shade500,
                                  side: BorderSide(
                                    color: widget.isMockExam
                                        ? Colors.orange.shade400
                                        : Colors.grey.shade600,
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(100)),
                                ),
                                child: Text(
                                  widget.isMockExam ? 'Skip (1x)' : 'Skip',
                                  style: const TextStyle(
                                      fontSize: 16, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ),
                        if (canSkip) const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 56,
                            child: ElevatedButton(
                              onPressed: (selectedOpt != null || hasAns) ? _nextQuestion : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF007AFF),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(100)),
                              ),
                              child: Text(
                                nextButtonText,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
