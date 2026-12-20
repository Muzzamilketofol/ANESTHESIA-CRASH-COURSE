import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AiTutorService {
  static String get _cloudFunctionUrl {
    final project = FirebaseAuth.instance.app.options.projectId;
    if (const bool.fromEnvironment('LOCAL_EMULATORS')) {
      return 'http://127.0.0.1:5001/$project/us-central1/explainQuestion';
    }
    return 'https://us-central1-$project.cloudfunctions.net/explainQuestion';
  }

  static Future<void> askAiTutor({
    required BuildContext context,
    required Map<String, dynamic> currentQ,
  }) async {
    final String questionText = currentQ['question']?.toString() ?? '';
    final String explanationText = currentQ['explanation']?.toString() ?? 'None';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Text("AI is thinking... 🧠"),
          ],
        ),
      ),
    );

    try {
      final user = FirebaseAuth.instance.currentUser;
      final token = await user?.getIdToken();
      if (token == null) throw StateError('Sign in required');

      final response = await http
          .post(
            Uri.parse(_cloudFunctionUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'data': {
                'question': questionText,
                'explanation': explanationText,
              },
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw StateError('AI Tutor request failed with HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final result = data['result'] as Map<String, dynamic>?;
      final finalAiText = result?['explanation'] as String?;
      if (finalAiText == null || finalAiText.isEmpty) {
        throw StateError('AI Tutor returned an empty explanation');
      }

      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: Colors.purple),
                SizedBox(width: 8),
                Text('AI Tutor'),
              ],
            ),
            content: SingleChildScrollView(
              child: Text(finalAiText, style: const TextStyle(height: 1.5, fontSize: 15)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it!',
                    style: TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('AI Tutor is unavailable. Please try again.'),
        ));
      }
    }
  }
}
