import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'cache_service.dart';
import 'learning.dart';
import 'study_store.dart';
import 'quiz_screen.dart';
import 'quiz/quiz_helpers.dart';
import 'quiz/quiz_widgets.dart';
import 'quiz/exam_results_screen.dart';

class NotebookScreen extends StatefulWidget {
  const NotebookScreen({super.key, required this.store});
  final StudyStore store;
  @override
  State<NotebookScreen> createState() => _NotebookState();
}

class _NotebookState extends State<NotebookScreen> {
  final bank = CacheService.bank;
  StudyStore get store => widget.store;
  String filter = 'Saved';
  DocumentSnapshot? cursor;
  bool done = false, busy = false;
  Future<void> previous() async {
    setState(() => busy = true);
    try {
      final query = FirebaseFirestore.instance
          .collection('users')
          .doc(store.uid)
          .collection('flagged_questions')
          .orderBy(FieldPath.documentId)
          .limit(10);
      final result =
          await (cursor == null ? query : query.startAfterDocument(cursor!))
              .get();
      cursor = result.docs.lastOrNull;
      done = result.docs.length < 10;
      final count = store.saved.length;
      for (final row in result.docs) {
        final q = row.data();
        final id = questionId(q);
        if (bank.items.containsKey(id)) {
          store.saved.add(id);
          continue;
        }
        final matches = bank.items.keys
            .where(
              (id) => normalized(stem(bank.items[id]!)) == normalized(stem(q)),
            )
            .take(2);
        if (matches.length == 1) store.saved.add(matches.first);
      }
      await store.persist();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added ${store.saved.length - count} matching bookmarks from ${result.docs.length} entries.',
            ),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load earlier bookmarks.')),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> run(List<String> ids) async {
    await startSession(context, store, filter, ids);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final plan = RevisionPlan(bank, store.records);
    final ids = bank.distinct(
      filter == 'Saved'
          ? store.saved
          : store.records.keys.where((id) {
              final r = plan.record(id);
              if (r == null) return false;
              if (filter == 'Mistakes') return r['last'] == false;
              if (filter == 'Confident misses')
                return r['last'] == false && r['confidence'] == 'sure';
              return r['confidence'] == 'guess';
            }),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Notebook')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: ids.length + 1,
          itemBuilder: (context, i) {
            if (i == 0)
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final name in [
                        'Saved',
                        'Mistakes',
                        'Confident misses',
                        'Guesses',
                      ])
                        ChoiceChip(
                          label: Text(name),
                          selected: filter == name,
                          onSelected: (_) => setState(() => filter = name),
                        ),
                    ],
                  ),
                  if (filter == 'Saved' && !store.guest && !done)
                    TextButton(
                      onPressed: busy ? null : previous,
                      child: const Text('Import next 10 older cloud bookmarks'),
                    ),
                  if (ids.isEmpty)
                    const Text('No questions here yet.')
                  else
                    FilledButton(
                      onPressed: () => run(ids),
                      child: Text('Practise ${ids.length} questions'),
                    ),
                ],
              );
            final id = ids[i - 1], q = bank.items[id]!;
            return ListTile(
              title: Text(
                stem(q),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(chapter(q)),
              onTap: () => run([id]),
              trailing: IconButton(
                tooltip: 'Bookmark',
                icon: Icon(
                  store.saved.contains(id)
                      ? Icons.bookmark
                      : Icons.bookmark_outline,
                ),
                onPressed: () async {
                  await store.toggle(id);
                  if (mounted) setState(() {});
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class RecallScreen extends StatefulWidget {
  const RecallScreen({super.key, required this.store, required this.ids});
  final StudyStore store;
  final List<String> ids;
  @override
  State<RecallScreen> createState() => _RecallState();
}

class _RecallState extends State<RecallScreen> {
  int index = 0;
  bool show = false;
  @override
  Widget build(BuildContext context) {
    final id = widget.ids[index], q = CacheService.bank.items[id]!;
    return Scaffold(
      appBar: AppBar(
        title: Text('Viva · ${index + 1} of ${widget.ids.length}'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: ValueKey(id),
              padding: const EdgeInsets.all(18),
              children: [
                Text(stem(q), style: Theme.of(context).textTheme.titleLarge),
                if (figure(q).isNotEmpty) QuizImagePreview(imageUrl: figure(q)),
                for (final o in QuizHelpers.extractOptions(q))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(o),
                  ),
                const SizedBox(height: 20),
                if (!show) ...[
                  const Text(
                    'Give your answer aloud. Explain the key finding and why the alternatives are less likely.',
                  ),
                  FilledButton(
                    onPressed: () => setState(() => show = true),
                    child: const Text('Reveal answer'),
                  ),
                ] else ...[
                  Text(
                    QuizHelpers.getFullCorrectAnswer(
                      q,
                      QuizHelpers.extractOptions(q),
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  QuizExplanationCard(explanation: rationale(q)),
                  OutlinedButton(
                    onPressed: widget.store.saved.contains(id)
                        ? null
                        : () async {
                            await widget.store.toggle(id);
                            if (mounted) setState(() {});
                          },
                    child: Text(
                      widget.store.saved.contains(id)
                          ? 'Saved'
                          : 'Save for review',
                    ),
                  ),
                  FilledButton(
                    onPressed: () {
                      if (index == widget.ids.length - 1) {
                        Navigator.pop(context);
                      } else {
                        setState(() {
                          index++;
                          show = false;
                        });
                      }
                    },
                    child: Text(
                      index == widget.ids.length - 1 ? 'Finish' : 'Next card',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
