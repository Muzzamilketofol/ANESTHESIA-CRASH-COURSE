import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'learning.dart';
import 'study_store.dart';
import 'quiz_screen.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({
    super.key,
    required this.store,
    required this.plan,
    required this.onChanged,
  });
  final StudyStore store;
  final RevisionPlan plan;
  final Future<void> Function() onChanged;
  Future<void> previous(BuildContext context) async {
    try {
      final result = await FirebaseFirestore.instance
          .collection('users')
          .doc(store.uid)
          .collection('exam_history')
          .orderBy('timestamp', descending: true)
          .limit(10)
          .get();
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (_) => SimpleDialog(
          title: const Text('Last 10 legacy results'),
          children: [
            if (result.docs.isEmpty)
              const ListTile(title: Text('No earlier results found.')),
            for (final row in result.docs)
              ListTile(
                title: Text("${row.data()['score']} / ${row.data()['total']}"),
                subtitle: Text(
                  row.data()['category']?.toString() ?? 'Earlier exam',
                ),
              ),
          ],
        ),
      );
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to retrieve previous results.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bank = plan.bank;
    final ids = bank.distinct(
      store.records.keys.where((id) => plan.record(id) != null),
    );
    final rows = ids.map((id) => plan.record(id)!);
    final retakes = rows.where((r) => r['retest'] != null);
    final theme = Theme.of(context);
    Future<void> run(String name, List<String> ids) async {
      await startSession(context, store, name, ids);
      await onChanged();
    }

    Widget topic(TopicResult t) {
      final related = plan.chapterFor(t.name), q = bank.items[related.first]!;
      final title = chapter(q);
      final fresh = plan.targeted(t.name, unseenOnly: true);
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.name, style: theme.textTheme.titleMedium),
              Text(
                '${t.level} · ${t.correct}/${t.total} first attempts correct',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(
                  value: t.rate,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              if (t.misconceptions > 0)
                Text(
                  '${t.misconceptions} confident mistakes · revisit the reasoning.',
                ),
              if (t.retakes > 0)
                Text('${t.retained}/${t.retakes} recalled after a day or more'),
              const SizedBox(height: 8),
              Text("Suggested reading · ${bookName(q['volumeId'])} / $title"),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: () => run(t.name, plan.targeted(t.name)),
                    child: const Text('Targeted drill'),
                  ),
                  if (fresh.isNotEmpty)
                    TextButton(
                      onPressed: () => run(t.name, fresh),
                      child: Text('${fresh.length} unseen'),
                    ),
                  TextButton(
                    onPressed: () =>
                        run(title, bank.chapters[q['volumeId']]![title]!),
                    child: const Text('Open chapter'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Your revision', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            if (ids.isEmpty)
              const Text(
                'Finish a practice set to see which topics need attention.',
              )
            else ...[
              Text(
                "${rows.where((r) => r['first'] == true).length} / ${ids.length} first attempts correct",
                style: theme.textTheme.titleMedium,
              ),
              Text(
                retakes.isEmpty
                    ? 'Try again after 24 hours to measure recall.'
                    : "${retakes.where((r) => r['retest'] == true).length} / ${retakes.length} delayed retries correct",
              ),
              const SizedBox(height: 18),
              Text('Topic feedback', style: theme.textTheme.titleLarge),
              const Text(
                'Based on your latest 20 distinct questions per topic. A rating needs 10 questions across two sessions. Topic labels are estimates.',
              ),
              const SizedBox(height: 8),
              ...plan.results.map(topic),
            ],
            const SizedBox(height: 20),
            Text('Recent sessions', style: theme.textTheme.titleLarge),
            for (final r in store.history.take(12))
              ListTile(
                title: Text(r['title']),
                subtitle: Text(
                  "${dayKey(DateTime.fromMillisecondsSinceEpoch(r['at']))} · ${r['skipped']} skipped",
                ),
                trailing: Text("${r['score']} / ${r['total']}"),
              ),
            if (!store.guest)
              TextButton(
                onPressed: () => previous(context),
                child: const Text('View earlier cloud results'),
              ),
          ],
        ),
      ),
    );
  }
}
