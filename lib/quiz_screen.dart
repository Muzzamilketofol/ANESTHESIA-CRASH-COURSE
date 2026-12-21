import 'dart:async';
import 'package:flutter/material.dart';
import 'cache_service.dart';
import 'learning.dart';
import 'main.dart' show readingScale;
import 'study_store.dart';
import 'quiz/exam_results_screen.dart';
import 'quiz/quiz_dialogs.dart';
import 'quiz/quiz_helpers.dart';
import 'quiz/quiz_widgets.dart';

Future<void> startSession(
  BuildContext context,
  StudyStore store,
  String title,
  Iterable<String> ids, {
  int? minutes,
  Session? resume,
}) async {
  final bank = CacheService.bank;
  final keys = bank.distinct(ids);
  if (keys.isEmpty || resume != null && !resume.compatible(bank)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          resume != null
              ? 'Questions have changed. Start a new set from the library.'
              : 'No matching questions in this bank.',
        ),
      ),
    );
    return;
  }
  final s = resume ?? Session(title, keys, bank, minutes: minutes);
  await store.checkpoint(s);
  if (!context.mounted) return;
  final result = await Navigator.push<RowData>(
    context,
    MaterialPageRoute(
      builder: (_) => QuizScreen(store: store, session: s),
    ),
  );
  if (!context.mounted || result == null) return;
  final redo = await Navigator.push<List<String>>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          ExamResultsScreen(session: s, summary: result, bank: bank),
    ),
  );
  if (context.mounted && redo != null)
    await startSession(context, store, 'Retry missed questions', redo);
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.store, required this.session});
  final StudyStore store;
  final Session session;
  @override
  State<QuizScreen> createState() => _QuizState();
}

class _QuizState extends State<QuizScreen> with WidgetsBindingObserver {
  Session get s => widget.session;
  String get id => s.keys[s.position];
  final bank = CacheService.bank;
  late final time = ValueNotifier<int>(s.mock ? s.remaining(nowMs) : 0);
  Timer? timer;
  bool finishing = false, confirm = false;
  final watch = Stopwatch();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    watch.start();
    if (s.mock) {
      timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) tick();
      });
    }
  }

  void tick() {
    time.value = s.remaining(nowMs);
    if (time.value == 0 && ModalRoute.of(context)?.isCurrent == true)
      unawaited(finish());
  }

  void elapsed() {
    if (!s.answers.containsKey(id) || s.mock)
      s.seconds[id] = (s.seconds[id] ?? 0) + watch.elapsed.inSeconds;
    watch.reset();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (finishing) return;
    if (state == AppLifecycleState.resumed) {
      watch.start();
      if (s.mock) tick();
    } else {
      watch.stop();
      elapsed();
      save();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    time.dispose();
    super.dispose();
  }

  void save() => unawaited(widget.store.checkpoint(s));
  void go(int index) {
    elapsed();
    if (!s.answers.containsKey(id)) s.skipped.add(id);
    setState(() {
      confirm = false;
      s.position = index;
    });
    save();
  }

  Future<void> finish() async {
    if (finishing) return;
    setState(() => finishing = true);
    timer?.cancel();
    elapsed();
    final summary = await widget.store.finish(s, bank);
    if (mounted) Navigator.pop(context, summary);
  }

  void answer(String option) {
    if (finishing || !s.mock && s.answers.containsKey(id)) return;
    if (s.mock && s.remaining(nowMs) == 0) {
      tick();
      return;
    }
    elapsed();
    setState(() {
      s.answers[id] = option;
      s.skipped.remove(id);
      confirm = false;
    });
    save();
  }

  @override
  Widget build(BuildContext context) {
    final q = bank.items[id]!, opts = QuizHelpers.extractOptions(q);
    final key = QuizHelpers.getFullCorrectAnswer(q, opts),
        chosen = s.answers[id];
    final last = s.position == s.keys.length - 1;
    final missing = s.keys.length - s.answers.length;
    final first = s.keys.indexWhere((k) => !s.answers.containsKey(k));
    final theme = Theme.of(context);
    final stemPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${bookName(q['volumeId'])}  /  ${chapter(q)}',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 10),
        SelectableText(
          stem(q),
          style: theme.textTheme.titleMedium?.copyWith(height: 1.52),
        ),
        if (figure(q).isNotEmpty) QuizImagePreview(imageUrl: figure(q)),
        if (q['figureSource'] != null)
          Text(q['figureSource'], style: theme.textTheme.bodySmall),
        const SizedBox(height: 14),
      ],
    );
    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chosen == null || s.mock) ...[
          Text(
            'How confident are you? (optional)',
            style: theme.textTheme.bodySmall,
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final label in ['Guess', 'Unsure', 'Sure'])
                ChoiceChip(
                  label: Text(label),
                  selected: s.confidence[id] == label.toLowerCase(),
                  onSelected: (value) {
                    setState(() {
                      if (value) {
                        s.confidence[id] = label.toLowerCase();
                      } else {
                        s.confidence.remove(id);
                      }
                    });
                    save();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        for (final (index, o) in opts.indexed)
          QuizOptionCard(
            option: o,
            index: index,
            isSelected: chosen == o,
            hasAnswered: chosen != null,
            isMockExam: s.mock,
            isCorrect: QuizHelpers.isAnswerCorrect(o, key),
            onTap: () => answer(o),
          ),
        if (!s.mock && chosen != null) ...[
          Text(
            QuizHelpers.isAnswerCorrect(chosen, key)
                ? 'Correct'
                : 'Correct answer · $key',
            style: theme.textTheme.titleMedium,
          ),
          QuizExplanationCard(explanation: rationale(q)),
        ],
        TextButton.icon(
          onPressed: () => QuizDialogs.showErrorReportDialog(
            context: context,
            currentQ: q,
            bookTitle: bookName(q['volumeId']),
            chapterTitle: chapter(q),
          ),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Report question'),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Question ${s.position + 1} of ${s.keys.length}',
          style: theme.textTheme.titleSmall,
        ),
        actions: [
          if (s.mock) QuizTimerBadge(remainingSecondsNotifier: time),
          IconButton(
            tooltip: 'Bookmark',
            icon: Icon(
              widget.store.saved.contains(id)
                  ? Icons.bookmark
                  : Icons.bookmark_border,
            ),
            onPressed: () {
              unawaited(widget.store.toggle(id));
              setState(() {});
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: s.answers.length / s.keys.length,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            ListenableBuilder(
              listenable: widget.store,
              builder: (_, _) => widget.store.failed
                  ? Text(widget.store.status)
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                    MediaQuery.textScalerOf(context).scale(1) *
                        readingScale.value,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, c) {
                    Widget scroll(Widget child) => SingleChildScrollView(
                      key: ValueKey(id),
                      padding: const EdgeInsets.all(18),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 740),
                          child: child,
                        ),
                      ),
                    );
                    return c.maxWidth >= 840 &&
                            MediaQuery.textScalerOf(context).scale(1) < 1.45
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: scroll(stemPanel)),
                              const VerticalDivider(width: 1),
                              Expanded(child: scroll(choices)),
                            ],
                          )
                        : scroll(Column(children: [stemPanel, choices]));
                  },
                ),
              ),
            ),
            if (confirm && missing > 0)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('$missing unanswered  '),
                  TextButton(
                    onPressed: () => go(first),
                    child: const Text('Review skipped'),
                  ),
                  FilledButton(
                    onPressed: finish,
                    child: const Text('Submit anyway'),
                  ),
                ],
              )
            else
              SafeArea(
                top: false,
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous question',
                        onPressed: s.position == 0
                            ? null
                            : () => go(s.position - 1),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      if (!last)
                        TextButton(
                          onPressed: () => setState(() => confirm = true),
                          child: const Text('Finish'),
                        ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FilledButton(
                          onPressed: finishing
                              ? null
                              : () {
                                  if (!last) {
                                    go(s.position + 1);
                                  } else if (missing > 0) {
                                    setState(() => confirm = true);
                                  } else {
                                    finish();
                                  }
                                },
                          child: Text(
                            last
                                ? 'Submit'
                                : chosen == null
                                ? 'Skip'
                                : 'Next question',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
