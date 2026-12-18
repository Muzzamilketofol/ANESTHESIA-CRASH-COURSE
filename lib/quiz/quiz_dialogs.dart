import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'quiz_helpers.dart';

class QuizDialogs {
  /// Opens a modal dialog for reporting an error in a question
  static void showErrorReportDialog({
    required BuildContext context,
    required Map<String, dynamic> currentQ,
    String? bookTitle,
    String? chapterTitle,
  }) {
    final TextEditingController reportController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Report an Error 🚩'),
        content: TextField(
          controller: reportController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'e.g., The correct NPO guideline is now 2 hours for clear fluids...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (reportController.text.trim().isEmpty) return;
              final user = FirebaseAuth.instance.currentUser;
              final List<String> opts = QuizHelpers.extractOptions(currentQ);
              final String correctAns = QuizHelpers.getFullCorrectAnswer(currentQ, opts);

              await FirebaseFirestore.instance.collection('reported_errors').add({
                'userEmail': user?.email,
                'uid': user?.uid,
                'timestamp': FieldValue.serverTimestamp(),
                'book': bookTitle ?? 'Global',
                'chapter': chapterTitle ?? 'Global',
                'question': currentQ['question'],
                'reportNote': reportController.text.trim(),
                'bookId': currentQ['volumeId']?.toString() ?? bookTitle ?? '',
                'questionId': currentQ['id']?.toString() ?? '',
                'chapterSource': currentQ['chapterSource']?.toString() ?? '',
                'options': opts,
                'correctAnswer': correctAns,
                'explanation': currentQ['explanation']?.toString() ?? '',
                'status': 'pending',
              });

              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Report securely submitted to admins. Thank you! 🛡️'),
                  backgroundColor: Colors.green,
                ));
              }
            },
            child: const Text('Submit Report'),
          ),
        ],
      ),
    );
  }

  /// Opens an early submit confirmation dialog for mock exams
  static void showEarlySubmitDialog({
    required BuildContext context,
    required VoidCallback onConfirmSubmit,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit Mock Exam?'),
        content: const Text(
          'Are you sure you want to submit your exam early? Any unanswered questions will be marked incorrect.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () {
              Navigator.pop(context);
              onConfirmSubmit();
            },
            child: const Text('Submit', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
