import 'package:flutter/material.dart';
import '../learning.dart';
import '../study_store.dart';
import 'quiz_helpers.dart';
import 'quiz_widgets.dart';

String rationale(RowData q) {
  final text = q['explanation'];
  if (text is String && text.isNotEmpty) return text;
  final options = q['a'] ?? q['options'];
  if (options is List) {
    for (final o in options.whereType<Map>()) {
      if (o['isCorrect'] == true || o['correct'] == true)
        return o['explanation']?.toString() ?? '';
    }
  }
  return '';
}

class ExamResultsScreen extends StatefulWidget {
  const ExamResultsScreen({
    super.key,
    required this.session,
    required this.summary,
    required this.bank,
  });
  final Session session;
  final RowData summary;
  final QuestionIndex bank;
  @override
  State<ExamResultsScreen> createState() => _ResultsState();
}

class _ResultsState extends State<ExamResultsScreen> {
  bool missedOnly = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.session, r = widget.summary, b = widget.bank;
    String key(String id) => QuizHelpers.getFullCorrectAnswer(
      b.items[id]!,
      QuizHelpers.extractOptions(b.items[id]!),
    );
    final missed = s.keys
        .where(
          (id) => !QuizHelpers.isAnswerCorrect(s.answers[id] ?? '', key(id)),
        )
        .toList();
    final ids = missedOnly ? missed : s.keys;
    return Scaffold(
      appBar: AppBar(title: const Text('Session review')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: ids.length + 1,
              itemBuilder: (context, i) {
                if (i == 0)
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        "${r['score']} / ${r['total']} correct",
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Text(
                        "${missed.length - r['skipped']} incorrect · ${r['skipped']} skipped",
                      ),
                      if (missed.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, missed),
                          child: const Text('Retry incorrect and skipped'),
                        ),
                        SwitchListTile(
                          title: const Text('Show missed only'),
                          value: missedOnly,
                          onChanged: (v) => setState(() => missedOnly = v),
                        ),
                      ],
                      const SizedBox(height: 10),
                    ],
                  );
                final id = ids[i - 1], q = b.items[id]!;
                return Card(
                  key: ValueKey(id),
                  child: ExpansionTile(
                    title: Text(stem(q)),
                    subtitle: Text("${b.labels[id]} · ${chapter(q)}"),
                    leading: Icon(
                      s.answers[id] == null
                          ? Icons.skip_next
                          : missed.contains(id)
                          ? Icons.cancel_outlined
                          : Icons.check_circle_outline,
                    ),
                    childrenPadding: const EdgeInsets.all(12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (figure(q).isNotEmpty)
                        QuizImagePreview(imageUrl: figure(q)),
                      Text('Your answer · ${s.answers[id] ?? 'Skipped'}'),
                      Text(
                        'Correct · ${key(id)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      QuizExplanationCard(explanation: rationale(q)),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
