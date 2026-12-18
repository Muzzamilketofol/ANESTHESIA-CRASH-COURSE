import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'library_config.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  DateTime? _examDate;
  Map<String, List<String>> _schedule = {}; // 'YYYY-MM-DD' -> ['BookTitle_ChapterTitle', ...]
  List<String> _completedChapters = [];
  bool _isLoading = true;

  DateTime _focusedMonth = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      if (data['exam_date'] != null) {
        _examDate = DateTime.parse(data['exam_date']);
      }
      if (data['schedule'] != null) {
        Map<String, dynamic> rawSched = data['schedule'];
        _schedule = rawSched.map((key, value) => MapEntry(key, List<String>.from(value)));
      }
      if (data['completed_chapters'] != null) {
        _completedChapters = List<String>.from(data['completed_chapters']);
      }
    }
    setState(() => _isLoading = false);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 1000)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Color(0xFF007AFF))), 
          child: child!
        );
      }
    );

    if (picked != null) {
      await _generateSchedule(picked);
    }
  }

  Future<void> _generateSchedule(DateTime examDate) async {
    setState(() => _isLoading = true);

    // Flatten all chapters
    List<String> allChapters = [];
    for (var book in bookData) {
      final String bookTitle = book['bookTitle'];
      final List<dynamic> chapters = book['chapters'];
      for (var chapter in chapters) {
        allChapters.add('${bookTitle}_$chapter');
      }
    }

    // Determine available days
    DateTime today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    DateTime exam = DateTime(examDate.year, examDate.month, examDate.day);
    DateTime lastStudyDay = exam.subtract(const Duration(days: 7));

    if (lastStudyDay.isBefore(today)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not enough days to leave a 1-week buffer. Select a later date!')));
      }
      setState(() => _isLoading = false);
      return;
    }

    // Collect valid study days (excluding Sundays)
    List<DateTime> studyDays = [];
    DateTime current = today.add(const Duration(days: 1)); // start tomorrow
    while (current.isBefore(lastStudyDay) || current.isAtSameMomentAs(lastStudyDay)) {
      if (current.weekday != DateTime.sunday) {
        studyDays.add(current);
      }
      current = current.add(const Duration(days: 1));
    }

    Map<String, List<String>> newSchedule = {};
    
    // Mark every Sunday as Mock Exam 
    DateTime sunCurrent = today;
    while (sunCurrent.isBefore(exam)) {
      if (sunCurrent.weekday == DateTime.sunday) {
        newSchedule[sunCurrent.toIso8601String().split('T')[0]] = ['Mock_Exam'];
      }
      sunCurrent = sunCurrent.add(const Duration(days: 1));
    }

    if (studyDays.isNotEmpty) {
      // Distribute
      int chaptersPerDay = (allChapters.length / studyDays.length).ceil();
      if (chaptersPerDay < 1) chaptersPerDay = 1;
      
      int chapIdx = 0;
      for (var day in studyDays) {
        String dateKey = day.toIso8601String().split('T')[0];
        List<String> dailyChaps = [];
        for (int i = 0; i < chaptersPerDay; i++) {
          if (chapIdx < allChapters.length) {
            dailyChaps.add(allChapters[chapIdx]);
            chapIdx++;
          }
        }
        if (dailyChaps.isNotEmpty) {
          newSchedule[dateKey] = dailyChaps;
        }
      }
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'exam_date': examDate.toIso8601String(),
        'schedule': newSchedule,
      }, SetOptions(merge: true));
    }

    setState(() {
      _examDate = examDate;
      _schedule = newSchedule;
      _isLoading = false;
    });
    
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Personalized Schedule Generated! 🗓️', style: TextStyle(color: Colors.white)), backgroundColor: Colors.green));
  }

  void _showDayDetails(DateTime date, List<String> tasks) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              if (tasks.isEmpty)
                const Text('No tasks scheduled for today. Rest up! 💤')
              else if (tasks.contains('Mock_Exam'))
                const ListTile(
                  leading: Icon(Icons.psychology_rounded, color: Colors.purple, size: 32),
                  title: Text('Sunday Mock Examination', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Take a full Grand Mock Exam to track your progress.'),
                )
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      String t = tasks[index];
                      bool isDone = _completedChapters.contains(t);
                      List<String> parts = t.split('_');
                      String bookName = parts.isNotEmpty ? parts[0] : '';
                      String chapName = parts.length > 1 ? parts[1] : '';
                      return ListTile(
                        leading: Icon(isDone ? Icons.check_circle_rounded : Icons.menu_book_rounded, color: isDone ? Colors.green : Colors.blue),
                        title: Text(chapName),
                        subtitle: Text(bookName),
                        trailing: isDone ? const Text('Done', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)) : const Text('Pending', style: TextStyle(color: Colors.orange)),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      }
    );
  }

  Widget _buildCalendar() {
    int daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    int firstWeekday = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday;
    // Weekday 1 = Monday, 7 = Sunday. Let's make Sunday first (column 0).
    int emptyPrefixDays = firstWeekday == 7 ? 0 : firstWeekday;

    List<Widget> dayWidgets = [];
    
    // Headers
    List<String> days = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    for (var d in days) {
      dayWidgets.add(Center(child: Text(d, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))));
    }

    for (int i = 0; i < emptyPrefixDays; i++) {
      dayWidgets.add(const SizedBox());
    }

    for (int i = 1; i <= daysInMonth; i++) {
      DateTime currentDate = DateTime(_focusedMonth.year, _focusedMonth.month, i);
      String dateKey = currentDate.toIso8601String().split('T')[0];
      
      bool isToday = currentDate.year == DateTime.now().year && currentDate.month == DateTime.now().month && currentDate.day == DateTime.now().day;
      
      List<String> tasks = _schedule[dateKey] ?? [];
      bool hasMock = tasks.contains('Mock_Exam');
      bool isReviewWeek = _examDate != null && currentDate.isAfter(_examDate!.subtract(const Duration(days: 8))) && currentDate.isBefore(_examDate!.add(const Duration(days: 1)));
      bool isExamDay = _examDate != null && currentDate.year == _examDate!.year && currentDate.month == _examDate!.month && currentDate.day == _examDate!.day;

      bool allDone = tasks.isNotEmpty && !hasMock && tasks.every((t) => _completedChapters.contains(t));

      Color cellColor = Colors.transparent;
      if (isExamDay) cellColor = Colors.red.withOpacity(0.2);
      else if (isReviewWeek) cellColor = Colors.orange.withOpacity(0.1);

      Widget content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('$i', style: TextStyle(fontWeight: isToday ? FontWeight.bold : FontWeight.normal, color: isToday ? Colors.blue : null)),
          if (isExamDay) const Icon(Icons.flag_rounded, color: Colors.red, size: 12)
          else if (hasMock) const Icon(Icons.psychology_rounded, color: Colors.purple, size: 12)
          else if (allDone) const Icon(Icons.check_circle_rounded, color: Colors.green, size: 12)
          else if (tasks.isNotEmpty) const Icon(Icons.circle, color: Colors.blue, size: 6)
        ],
      );

      dayWidgets.add(
        InkWell(
          onTap: () => _showDayDetails(currentDate, tasks),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: cellColor,
              borderRadius: BorderRadius.circular(8),
              border: isToday ? Border.all(color: Colors.blue, width: 2) : Border.all(color: Colors.grey.withOpacity(0.2)),
            ),
            child: content,
          ),
        )
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(icon: const Icon(Icons.chevron_left_rounded), onPressed: () => setState(() => _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1))),
            Text('${_focusedMonth.year} - ${_focusedMonth.month.toString().padLeft(2,'0')}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            IconButton(icon: const Icon(Icons.chevron_right_rounded), onPressed: () => setState(() => _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1))),
          ],
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: dayWidgets,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Study Planner & Calendar')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF007AFF), width: 2)
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Board Exam Date', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(_examDate == null ? 'Not Set (Tap to Plan)' : '${_examDate!.year}-${_examDate!.month.toString().padLeft(2,'0')}-${_examDate!.day.toString().padLeft(2,'0')}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Icon(Icons.edit_calendar_rounded, color: Color(0xFF007AFF)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (_examDate != null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]
                ),
                child: _buildCalendar(),
              ),
              const SizedBox(height: 24),
              const Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.check_circle_rounded, color: Colors.green, size: 16), SizedBox(width: 8), Text('Completed Tasks')]),
                  Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.circle, color: Colors.blue, size: 16), SizedBox(width: 8), Text('Pending Tasks')]),
                  Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.psychology_rounded, color: Colors.purple, size: 16), SizedBox(width: 8), Text('Sunday Mock Exam')]),
                  Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.flag_rounded, color: Colors.red, size: 16), SizedBox(width: 8), Text('Exam Day')]),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: Colors.orange),
                    SizedBox(width: 12),
                    Expanded(child: Text('The final 7 days before your exam are reserved for comprehensive review and mock examinations. No new chapters will be scheduled during this week.', style: TextStyle(color: Colors.orange))),
                  ],
                ),
              )
            ] else ...[
              const Center(child: Padding(
                padding: EdgeInsets.all(32.0),
                child: Text('Set an exam date to generate your personalized study calendar!', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: Colors.grey)),
              ))
            ],
          ],
        ),
      ),
    );
  }
}
