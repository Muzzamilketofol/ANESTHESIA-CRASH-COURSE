import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AiTutorService {
  static const String _cloudFunctionUrl =
      'https://us-central1-anesthesia-crash-course.cloudfunctions.net/explainQuestion';

  /// Generates the standard FCPS expert explanation prompt
  static String buildPrompt({
    required String question,
    required String explanation,
  }) {
    return '''
You are an expert anesthesiology mentor guiding an individual doctor preparing for their FCPS Anesthesiology exam. 

Please explain this medical question clearly and concisely in a highly professional tone. Format your response using clean bullet points. Break down exactly why the correct answer is right, and briefly explain why the other options are incorrect.

At the end of your response, provide a section titled "FCPS Exam Pearls" containing 2 to 3 high-yield, easily memorizable facts related to this topic.

Do not use emojis, unnecessary text formatting, or conversational filler. Do not end the response by prompting the user or asking if they have more questions.

Question: $question
Provided Explanation: ${explanation.isEmpty ? 'None' : explanation}
''';
  }

  /// Requests AI explanation with dual-layer fallback:
  /// 1. Tries Firebase Cloud Function proxy (no client-side API key exposed)
  /// 2. Falls back to direct Gemini REST API with Firestore config key if proxy is not yet deployed
  static Future<void> askAiTutor({
    required BuildContext context,
    required Map<String, dynamic> currentQ,
  }) async {
    final String questionText = currentQ['question']?.toString() ?? '';
    final String explanationText = currentQ['explanation']?.toString() ?? 'None';
    final String prompt = buildPrompt(
      question: questionText,
      explanation: explanationText,
    );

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

    String? aiResponseText;

    try {
      // 1. Attempt Cloud Function proxy invocation
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        try {
          final idToken = await user.getIdToken();
          final proxyResponse = await http
              .post(
                Uri.parse(_cloudFunctionUrl),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $idToken',
                },
                body: jsonEncode({
                  'data': {
                    'question': questionText,
                    'explanation': explanationText,
                  }
                }),
              )
              .timeout(const Duration(seconds: 10));

          if (proxyResponse.statusCode == 200) {
            final proxyData = jsonDecode(proxyResponse.body);
            final result = proxyData['result'] ?? proxyData;
            if (result['explanation'] != null) {
              aiResponseText = result['explanation'].toString();
            }
          }
        } catch (proxyError) {
          debugPrint('Cloud Function proxy bypassed/offline: $proxyError');
        }
      }

      // 2. Fallback to direct Gemini REST API if proxy did not return
      if (aiResponseText == null) {
        final configSnap =
            await FirebaseFirestore.instance.collection('config').doc('api_keys').get();
        final apiKey = configSnap.data()?['gemini'] as String?;

        if (apiKey == null || apiKey.isEmpty || apiKey == 'YOUR_API_KEY_HERE') {
          if (context.mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('AI Tutor is offline. Admin must set the Gemini API Key.'),
            ));
          }
          return;
        }

        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${apiKey.trim()}',
        );

        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [{'text': prompt}]
              }
            ]
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['candidates'] != null && (data['candidates'] as List).isNotEmpty) {
            aiResponseText = data['candidates'][0]['content']['parts'][0]['text'];
          }
        } else {
          throw Exception('HTTP ${response.statusCode}: ${response.body}');
        }
      }

      final String finalAiText =
          aiResponseText ?? "Sorry, the AI couldn't generate a response.";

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
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('AI Error: $e')));
      }
    }
  }
}
