import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  final List<Map<String, dynamic>> _slides = [
    {
      'title': 'Welcome to the Ultimate\nMCQ Bank',
      'description': 'Master your curriculum with an easy user interface, smart spaced repetition, and an intelligent quiz engine.',
      'icon': Icons.rocket_launch_rounded,
      'color': Colors.blue,
    },
    {
      'title': 'Study by Chapter',
      'description': 'Access the full 9-book curriculum. Select individual chapters to study or resume paused sessions from where you left off.',
      'icon': Icons.menu_book_rounded,
      'color': Colors.indigo,
    },
    {
      'title': 'Mock Exams & Daily Grind',
      'description': 'Test your limits with a Global Mock Exam across all books, or use the Daily Grind to review your weakest areas using Spaced Repetition.',
      'icon': Icons.psychology_alt_rounded,
      'color': Colors.purple,
    },
    {
      'title': 'Quiz Navigation',
      'description': 'Swipe left or right to quickly move between questions. You can also use the bottom navigation buttons to move around, or flag questions for later review.',
      'icon': Icons.swipe_rounded,
      'color': Colors.teal,
    },
    {
      'title': 'Powerful Dashboard',
      'description': 'Use the top menu to access your Study Planner 📅, Global Search 🔍 to find any MCQ, Analytics 📊 to track performance, and Dark Mode 🌙 to study at night. Quizzes pause automatically!',
      'icon': Icons.space_dashboard_rounded,
      'color': Colors.orange,
    },
    {
      'title': 'Study Planner &\nGlobal Ranking',
      'description': 'Let the intelligent Study Planner automatically build your study schedule. Then, check your Percentile Ranking to compare your exam preparedness against all other users!',
      'icon': Icons.leaderboard_rounded,
      'color': Colors.deepOrange,
    },
  ];

  void _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_intro', true);
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => AuthGuard()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            itemCount: _slides.length,
            itemBuilder: (context, index) {
              final slide = _slides[index];
              return Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: slide['color'].withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        slide['icon'],
                        size: 100,
                        color: slide['color'],
                      ),
                    ),
                    const SizedBox(height: 60),
                    Text(
                      slide['title'],
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      slide['description'],
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Positioned(
            bottom: 50,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Pagination Dots
                Row(
                  children: List.generate(
                    _slides.length,
                    (index) => AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.only(right: 8),
                      height: 8,
                      width: _currentIndex == index ? 24 : 8,
                      decoration: BoxDecoration(
                        color: _currentIndex == index ? const Color(0xFF007AFF) : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                // Next/Start Button
                ElevatedButton(
                  onPressed: () {
                    if (_currentIndex == _slides.length - 1) {
                      _finishOnboarding();
                    } else {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007AFF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  child: Text(
                    _currentIndex == _slides.length - 1 ? 'Get Started' : 'Next',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
