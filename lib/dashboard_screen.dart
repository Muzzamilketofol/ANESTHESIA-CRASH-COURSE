import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'analytics_screen.dart';
import 'cache_service.dart';
import 'learning.dart';
import 'library_config.dart';
import 'must_do_topics_screen.dart';
import 'notebook_screen.dart';
import 'planner_screen.dart';
import 'quiz_screen.dart';
import 'quiz/bank_requirements.dart';
import 'settings_screen.dart';
import 'study_home.dart';
import 'study_store.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardState();
}

class _DashboardState extends State<DashboardScreen> {
  late final StudyStore store;
  QuestionIndex get bank => CacheService.bank;
  late RevisionPlan plan;
  int tab = 0, minutes = 15;
  bool ready = false, busy = false, update = false;
  RowData flags = {};
  String message = '';
  bool enabled(String k) => flags['${k}_enabled'] != false;
  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser!;
    store = StudyStore(user.uid, guest: user.isAnonymous);
    useSchedule();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refresh();
    });
    notices();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  Future<void> notices() async {
    final db = FirebaseFirestore.instance;
    try {
      final snap = await db.collection('config').doc('settings').get();
      if (mounted) setState(() => flags = snap.data() ?? {});
      final news = await db
          .collection('global_announcements')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();
      final data = news.docs.firstOrNull?.data();
      if (data != null && mounted) {
        final start = data['scheduledStart'] as Timestamp?,
            end = data['scheduledExpiry'] as Timestamp?,
            now = DateTime.now();
        if (data['isActive'] != false &&
            (start == null || !now.isBefore(start.toDate())) &&
            (end == null || now.isBefore(end.toDate())))
          setState(() => message = data['message'] ?? '');
      }
    } catch (_) {
      /* Optional when offline. */
    }
  }

  Future<void> refresh() async {
    if (!mounted) return;
    plan = RevisionPlan(bank, store.records);
    setState(() => ready = true);
    final available = await CacheService.checkForBundleUpdate();
    if (mounted) setState(() => update = available && !CacheService.imported);
  }

  Future<void> open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    await refresh();
  }

  void settings() => open(SettingsScreen(store: store));
  Future<void> download() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await CacheService.downloadDatabaseBundle();
      await loadLibraryConfig();
      await refresh();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Download failed. Try again online or import a bank in Settings.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> run(
    String title,
    Iterable<String> ids, {
    Session? draft,
    int? duration,
  }) async {
    await startSession(
      context,
      store,
      title,
      ids,
      resume: draft,
      minutes: duration,
    );
    await refresh();
  }

  void daily() => run(
    'Daily review',
    plan.daily(store.questionsFor(minutes), finalWeek: store.lastWeek),
  );
  void resume(Session s) => run(s.title, s.keys, draft: s);
  void notebook() => open(NotebookScreen(store: store));
  void useSchedule() {
    final label = store.schedule[dayKey(pakistanDay())] ?? '';
    minutes =
        int.tryParse(RegExp(r'\d+').firstMatch(label)?.group(0) ?? '') ?? 15;
  }

  Future<void> planner() async {
    await open(PlannerScreen(store: store));
    if (mounted) setState(useSchedule);
  }

  void topics() => open(MustDoTopicsScreen(store: store));
  StudyEntry entry(
    String title,
    String detail,
    IconData icon,
    VoidCallback tap, {
    VoidCallback? remove,
  }) => StudyEntry(
    title: title,
    detail: detail,
    icon: icon,
    onTap: tap,
    onRemove: remove,
  );
  Future<void> mock() async {
    final available = bank.distinct(bank.items.keys).length;
    final count = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Timed practice'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Mixed topics, one minute per question. The timer continues if you leave. Answers appear after submission.',
            ),
          ),
          for (final n in {
            for (final n in [10, 25, 50, 100])
              if (n <= available) n,
            if (available < 10) available,
          })
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, n),
              child: Text('$n questions · $n min'),
            ),
        ],
      ),
    );
    if (mounted && count != null)
      await run('Timed mock', plan.mock(count), duration: count);
  }

  Future<void> chapters(String volume) async {
    final chapters = bank.chapters[volume]!;
    int number(String s) =>
        int.tryParse(RegExp(r'\d+').firstMatch(s)?.group(0) ?? '') ?? 999;
    final names = chapters.keys.toList()
      ..sort((a, b) => number(a).compareTo(number(b)));
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .78,
        child: Column(
          children: [
            Text(
              bookName(volume),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final name in names)
                    ListTile(
                      title: Text(name),
                      subtitle: Text(
                        '${chapters[name]!.where((id) => plan.record(id) != null).length} of ${chapters[name]!.length} attempted',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(context, name),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) await run(selected, chapters[selected]!);
  }

  Widget today() {
    final drafts = store.recent;
    final focus = plan.focus;
    final today = store.schedule[dayKey(pakistanDay())];
    final timed = entry(
      'Daily review',
      '$minutes min · up to ${store.questionsFor(minutes)} questions\n${plan.due.length} due for review${store.lastWeek ? ' · Exam week' : ''}',
      Icons.play_arrow_rounded,
      daily,
    );
    final start = entry(
      busy ? 'Downloading…' : 'Download question bank',
      'Save the question bank once for offline study. You can also import a reviewed JSON file in Settings.',
      Icons.download_outlined,
      download,
    );
    final next = drafts.isNotEmpty
        ? entry(
            'Resume',
            '${drafts.first.title}\n${drafts.first.answers.length} of ${drafts.first.keys.length} answered',
            Icons.play_arrow,
            () => resume(drafts.first),
          )
        : null;
    final hasBank = bank.items.isNotEmpty;
    final action = entry(
      'Choose practice',
      'Study by topic or try a timed mock.',
      Icons.school_outlined,
      () => setState(() => tab = 1),
    );
    return StudyHome(
      focus: !hasBank
          ? start
          : next ??
                (today == 'Rest'
                    ? entry(
                        'Optional practice',
                        'Rest day · resume your plan tomorrow.',
                        Icons.weekend_outlined,
                        action.onTap,
                      )
                    : today == 'Mock · 60 min' && enabled('mock_exam')
                    ? entry(
                        'Choose timed mock',
                        'Today’s plan · timed practice',
                        Icons.timer_outlined,
                        mock,
                      )
                    : enabled('daily_grind')
                    ? timed
                    : action),
      onRefresh: refresh,
      notice: Column(
        children: [
          if (message.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.campaign_outlined),
                title: Text(message),
              ),
            ),
          if (update && hasBank)
            ListTile(
              title: const Text('Question bank update available'),
              trailing: const Icon(Icons.download_outlined),
              onTap: settings,
            ),
        ],
      ),
      controls: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (enabled('daily_grind') && hasBank) ...[
            Text(
              'Time for revision',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final n in [5, 15, 30, 60])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('$n min'),
                    selected: n == minutes,
                    onSelected: (_) => setState(() => minutes = n),
                  ),
              ],
            ),
          ],
          ListenableBuilder(
            listenable: store,
            builder: (_, _) => Text(
              store.status,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
      books: const [],
      sessions: [
        for (final s in drafts)
          entry(
            s.title,
            '${s.answers.length} of ${s.keys.length} answered${s.mock ? ' · timed' : ''}',
            Icons.history,
            () => resume(s),
            remove: () async {
              final remove = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Discard unfinished session?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Discard'),
                    ),
                  ],
                ),
              );
              if (remove == true) {
                await store.discard(s);
                await refresh();
              }
            },
          ),
      ],
      practice: [
        if (hasBank && next != null && enabled('daily_grind')) timed,
        if (hasBank && focus != null)
          entry(
            'Focus on ${focus.name}',
            '${focus.correct}/${focus.total} first attempts correct · targeted practice',
            Icons.track_changes,
            () => run(focus.name, plan.targeted(focus.name)),
          ),
        if (hasBank && plan.due.isNotEmpty)
          entry(
            'Review due questions',
            '${plan.due.length} ready · oldest first',
            Icons.replay,
            () => run('Due today', plan.due.take(store.questionsFor(minutes))),
          ),
        entry(
          'Study planner',
          '${today ?? 'Plan around duty days'}${store.daysLeft != null && store.daysLeft! >= 0 ? ' · ${store.daysLeft} days to exam' : ''}',
          Icons.event_outlined,
          planner,
        ),
        if (hasBank)
          action
        else
          entry(
            'Import bank',
            'Open Settings to choose a JSON file.',
            Icons.file_open_outlined,
            settings,
          ),
        if (hasBank && enabled('notebook'))
          entry(
            'Notebook',
            'Saved questions, mistakes and guesses',
            Icons.bookmarks_outlined,
            notebook,
          ),
      ],
    );
  }

  Widget page(List<Widget> widgets) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 800),
      child: ListView(
        key: PageStorageKey(tab),
        padding: const EdgeInsets.all(16),
        children: widgets,
      ),
    ),
  );
  Widget tile(String title, String detail, IconData icon, VoidCallback tap) =>
      Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          onTap: tap,
        ),
      );
  Widget practice() {
    final figures = bank.items.keys
        .where((id) => figure(bank.items[id]!).isNotEmpty)
        .toList();
    final calculations = bank.items.keys
        .where(
          (id) => RegExp(
            r'calculat|how (?:many|much)|clearance value|what is the .*dose|anion gap|systemic vascular resistance would',
          ).hasMatch(stem(bank.items[id]!).toLowerCase()),
        )
        .toList();
    final revised = bank.items.entries
        .where((e) => e.value['revision'] == clinicalRevision)
        .map((e) => e.key)
        .toList();
    return page([
      if (revised.isNotEmpty)
        tile(
          'Revised questions',
          '${revised.length} approved questions · Try the updated set',
          Icons.fact_check_outlined,
          () => run('Revised questions', revised),
        ),
      if (enabled('mock_exam'))
        tile(
          'Timed mock',
          'Balanced across available topics',
          Icons.timer_outlined,
          mock,
        ),
      if (store.lastMock.isNotEmpty)
        tile(
          'Review last mock',
          'Retry incorrect and skipped questions',
          Icons.history,
          () => run('Mock review', store.lastMock),
        ),
      if (enabled('notebook'))
        tile(
          'Notebook',
          'Focus on mistakes and guesses',
          Icons.bookmarks_outlined,
          notebook,
        ),
      if (figures.isNotEmpty)
        tile(
          'Image stations',
          '${figures.length} figures and tables · tap to enlarge',
          Icons.image_outlined,
          () => run('Image stations', figures..shuffle()),
        ),
      if (calculations.isNotEmpty)
        tile(
          'Calculations',
          'Practise numerical questions',
          Icons.calculate_outlined,
          () => run('Calculations', (calculations..shuffle()).take(10)),
        ),
      tile(
        'High-yield topics',
        'Focused sets for clinical revision',
        Icons.layers_outlined,
        topics,
      ),
      tile(
        'Viva & flashcards',
        'Verbal recall with a model answer',
        Icons.record_voice_over_outlined,
        () => open(RecallScreen(store: store, ids: plan.daily(10))),
      ),
      const SizedBox(height: 18),
      Text('By clinical topic', style: Theme.of(context).textTheme.titleLarge),
      const Text(
        'Topics are estimated from question text unless tagged by an editor.',
      ),
      for (final topic in bank.topics.keys.toList()..sort())
        ListTile(
          title: Text(topic),
          subtitle: Text(
            '${bank.topics[topic]!.length} questions · practise up to 10',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => run(topic, plan.targeted(topic, count: 10)),
        ),
    ]);
  }

  Widget library() => page([
    Text(
      '${bank.chapters.length} books · ${bank.items.length} available',
      style: Theme.of(context).textTheme.titleLarge,
    ),
    if (bank.excluded > 0)
      Text('${bank.excluded} held for review or missing content.'),
    const SizedBox(height: 16),
    if (enabled('notebook'))
      tile(
        'Bookmarks',
        '${store.saved.length} saved',
        Icons.bookmark_border,
        notebook,
      ),
    for (final volume in bank.chapters.keys.toList()..sort())
      tile(
        bookName(volume),
        '${bank.chapters[volume]!.length} chapters or papers',
        Icons.menu_book_outlined,
        () => chapters(volume),
      ),
  ]);
  @override
  Widget build(BuildContext context) {
    const labels = ['Today', 'Practice', 'Progress', 'Library'];
    const icons = [
      Icons.home_outlined,
      Icons.school_outlined,
      Icons.insights_outlined,
      Icons.menu_book_outlined,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(tab == 0 ? 'FCPS II · Anaesthesia' : labels[tab]),
        actions: [
          if (ready && enabled('search') && bank.items.isNotEmpty)
            IconButton(
              tooltip: 'Search questions',
              icon: const Icon(Icons.search),
              onPressed: () => open(SearchBank(store: store)),
            ),
          IconButton(
            tooltip: 'Settings',
            onPressed: busy ? null : settings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: !ready
            ? const Center(child: CircularProgressIndicator())
            : tab == 0
            ? today()
            : tab == 2
            ? AnalyticsScreen(plan: plan, store: store, onChanged: refresh)
            : bank.items.isEmpty
            ? page([
                tile(
                  'Download question bank',
                  'Save once for offline study',
                  Icons.download,
                  download,
                ),
              ])
            : tab == 1
            ? practice()
            : library(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: [
          for (var i = 0; i < 4; i++)
            NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
        ],
      ),
    );
  }
}

class SearchBank extends StatefulWidget {
  const SearchBank({super.key, required this.store});
  final StudyStore store;
  @override
  State<SearchBank> createState() => _SearchState();
}

class _SearchState extends State<SearchBank> {
  String term = '';
  @override
  Widget build(BuildContext context) {
    final bank = CacheService.bank;
    final ids = term.isEmpty
        ? <String>[]
        : bank.items.keys
              .where((id) => bank.search[id]!.contains(term))
              .take(100)
              .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Search questions')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search a topic, chapter or phrase',
                ),
                onChanged: (v) => setState(() => term = normalized(v)),
              ),
            ),
            if (term.isNotEmpty)
              Text('${ids.length == 100 ? 'First 100' : ids.length} matches'),
            Expanded(
              child: ListView.builder(
                itemCount: ids.length,
                itemBuilder: (context, i) {
                  final q = bank.items[ids[i]]!;
                  return ListTile(
                    title: Text(
                      stem(q),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${bookName(q['volumeId'])} · ${chapter(q)}',
                    ),
                    onTap: () => startSession(
                      context,
                      widget.store,
                      chapter(q),
                      [ids[i]],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
