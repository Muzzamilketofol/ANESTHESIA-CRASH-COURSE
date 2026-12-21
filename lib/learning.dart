import 'dart:convert';
import 'dart:math';
import 'quiz/quiz_helpers.dart';

typedef RowData = Map<String, dynamic>;

// A source document ID is only unique within its volume.
String questionId(RowData q) => jsonEncode([q['volumeId'], q['id']]);
String stem(RowData q) => (q['question'] ?? q['q'] ?? '').toString();
String figure(RowData q) => [q['imageUrl'], q['image']]
    .whereType<String>()
    .firstWhere((s) => s.trim().isNotEmpty, orElse: () => '')
    .trim();
String chapter(RowData q) => q['chapterSource']?.toString() ?? 'General';
String bookName(String id) =>
    const {
      'brain hall': 'Brain Hall',
      'bughdad': 'El-Boghdadly',
      'mcgraw_hill': 'McGraw-Hill',
    }[id] ??
    (id.isEmpty ? 'General' : id[0].toUpperCase() + id.substring(1));

// Use explicit faculty tags first. These broad fallback categories are for practice only.
final _rules = <String, RegExp>{
  'Obstetric anaesthesia': RegExp(
    r'obstetric|parturient|pregnan|eclamp|caesarean|cesarean|postpartum|uterine|placenta',
  ),
  'Paediatric anaesthesia': RegExp(
    r'pa?ediatric|neonat|infant|child\b|newborn',
  ),
  'Airway management': RegExp(
    r'airway|intubat|laryngosc|mallampati|laryngeal|cricothy|extubat',
  ),
  'Regional anaesthesia': RegExp(
    r'epidural|spinal ana?esthe|neuraxial|regional ana?esthe|plexus|nerve block|bier block',
  ),
  'Neuroanaesthesia': RegExp(
    r'intracranial|craniotom|neuroana?esthe|neurosurg|cerebral|neurologic',
  ),
  'Transfusion & fluids': RegExp(
    r'transfus|blood products|fluid management|blood loss|coagulation|crystalloid',
  ),
  'Equipment & monitoring': RegExp(
    r'equipment|monitori|machine|vaporis|vaporiz|capnog|pulse oxim|breathing system|waveform',
  ),
  'Cardiovascular': RegExp(
    r'cardiac|cardiovasc|coronary|aortic|mitral|myocard|electrocard|circulation|heart rate|arrhythm|ecg\b',
  ),
  'Respiratory physiology': RegExp(
    r'respirat|pulmonar|lung|alveol|ventilation|pneumothorax|hypoxa?emia',
  ),
  'Critical care': RegExp(
    r'critical care|intensive care|sepsis|septic|shock|\bicu\b|ards\b',
  ),
  'Pain management': RegExp(r'analges|pain|opioid'),
  'Pharmacology': RegExp(
    r'pharmac|kinetic|metaboli[sz]ed|receptor|propofol|sevoflurane|isoflurane|ketamine|rocuronium|thiopent',
  ),
  'Physics & statistics': RegExp(
    r'physics|statisti|sensitivity|specificity|confidence interval|randomi[sz]|measurement|gas law',
  ),
  'Emergencies': RegExp(
    r'anaphyl|malignant hyperthermia|resuscitation|arrest|emergenc',
  ),
  'Perioperative medicine': RegExp(
    r'preoperative|postoperative|perioperative|pre-operative|post-operative|recovery room|fasting',
  ),
};
String classify(RowData q) {
  final explicit = q['clinicalTopic']?.toString().trim();
  if (explicit != null && explicit.isNotEmpty) return explicit;
  for (final field in [stem(q), chapter(q)]) {
    final s = field.toLowerCase();
    for (final entry in _rules.entries) {
      if (entry.value.hasMatch(s)) return entry.key;
    }
  }
  return 'General anaesthesia';
}

String normalized(String s) =>
    s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
// This is a local change marker, never used for security or authorisation.
String revisionFor(RowData q) {
  final content = jsonEncode([
    stem(q),
    QuizHelpers.extractOptions(q),
    q['correctAnswer'],
    q['answer'],
    q['correct'],
    q['revision'],
    q['figureSource'],
  ]);
  var value = 0;
  for (final unit in content.codeUnits) {
    value = (value * 31 + unit) & 0x7fffffff;
  }
  return value.toRadixString(36);
}

String duplicateKey(RowData q) {
  final group = q['duplicateGroup'];
  if (group != null && group.toString().isNotEmpty) return 'group:$group';
  final options =
      QuizHelpers.extractOptions(q)
          .map((e) => normalized(e).replaceFirst(RegExp(r'^[a-e][.)]\s*'), ''))
          .toList()
        ..sort();
  return jsonEncode([
    normalized(stem(q)).replaceFirst(RegExp(r'^q?\d+[.):]\s*'), ''),
    options,
    // The same prompt and choices can refer to different graphs.
    if (figure(q).isNotEmpty) q['figureSource'] ?? figure(q).hashCode,
  ]);
}

bool eligible(RowData q) {
  if (QuizHelpers.pendingReview(q) ||
      q['withdrawn'] == true ||
      q['id'] == null ||
      stem(q).trim().isEmpty)
    return false;
  final opts = QuizHelpers.extractOptions(q);
  final answer = QuizHelpers.getFullCorrectAnswer(q, opts);
  return opts.length >= 2 &&
      opts.where((o) => QuizHelpers.isAnswerCorrect(o, answer)).length == 1;
}

class QuestionIndex {
  final Map<String, RowData> items = {};
  final Map<String, List<String>> topics = {};
  final Map<String, String> revisions = {},
      groups = {},
      labels = {},
      search = {};
  final Map<String, Map<String, List<String>>> chapters = {};
  int excluded = 0;
  QuestionIndex(Iterable<RowData> rows) {
    for (final q in rows) {
      if (!eligible(q)) {
        excluded++;
        continue;
      }
      final id = questionId(q), topic = classify(q);
      items[id] = q;
      revisions[id] = revisionFor(q);
      labels[id] = topic;
      groups[id] = duplicateKey(q);
      search[id] = normalized(
        '${stem(q)} ${q['explanation'] ?? ''} ${chapter(q)} $topic',
      );
      (topics[topic] ??= []).add(id);
      ((chapters[q['volumeId']] ??= {})[chapter(q)] ??= []).add(id);
    }
    for (final book in chapters.values) {
      for (final ids in book.values) {
        int order(String id) =>
            int.tryParse(items[id]!['masterQuestionNumber'].toString()) ?? 0;
        ids.sort((a, b) => order(a).compareTo(order(b)));
      }
    }
  }
  List<String> distinct(Iterable<String> ids) {
    final groupsSeen = <String>{};
    return ids
        .where((id) => items.containsKey(id) && groupsSeen.add(groups[id]!))
        .toList();
  }
}

class TopicResult {
  final String name;
  final List<String> ids;
  final int correct, sessions, retakes, retained, misconceptions;
  TopicResult(
    this.name,
    this.ids,
    this.correct,
    this.sessions,
    this.retakes,
    this.retained,
    this.misconceptions,
  );
  int get total => ids.length;
  double get rate => total == 0 ? 0 : correct / total;
  bool get established => total >= 10 && sessions >= 2;
  String get level => !established
      ? 'Gathering evidence'
      : rate < .6
      ? 'Priority revision'
      : rate < .70
      ? 'Reinforce'
      : rate < .85
      ? 'Developing'
      : 'Strong';
}

int nextInterval({
  required bool correct,
  required String confidence,
  required int previous,
  required int seconds,
}) {
  if (!correct) return 1;
  if (confidence == 'guess') return 2;
  if (confidence == 'unsure' || seconds > 100) return 3;
  if (previous == 0) return confidence == 'sure' ? 7 : 3;
  return previous <= 1
      ? 3
      : previous <= 3
      ? 7
      : previous <= 7
      ? 14
      : 30;
}

class RevisionPlan {
  final QuestionIndex bank;
  final Map<String, RowData> records;
  final int now;
  final Random random;
  RevisionPlan(this.bank, this.records, {int? at, Random? random})
    : now = at ?? DateTime.now().millisecondsSinceEpoch,
      random = random ?? Random();
  RowData? record(String id) {
    final r = records[id];
    return r != null && r['revision'] == bank.revisions[id] ? r : null;
  }

  late final seenGroups = {
    for (final id in records.keys)
      if (record(id) != null) bank.groups[id],
  };
  bool fresh(String id) => !seenGroups.contains(bank.groups[id]);
  late final List<String> due =
      (records.keys
          .where((id) => record(id) != null && records[id]!['due'] <= now)
          .toList()
        ..sort(
          (a, b) => (records[a]!['due'] as int).compareTo(records[b]!['due']),
        ));
  late final List<TopicResult> results = _results();
  List<TopicResult> _results() {
    final out = <TopicResult>[];
    for (final t in bank.topics.entries) {
      final seen = t.value.where((id) => record(id) != null).toList()
        ..sort(
          (a, b) =>
              (records[b]!['firstAt'] as int).compareTo(records[a]!['firstAt']),
        );
      final ids = bank.distinct(seen).take(20).toList();
      if (ids.isEmpty) continue;
      final rows = ids.map((id) => records[id]!);
      out.add(
        TopicResult(
          t.key,
          ids,
          rows.where((r) => r['first'] == true).length,
          rows.map((r) => r['session']).toSet().length,
          rows.where((r) => r['retest'] != null).length,
          rows.where((r) => r['retest'] == true).length,
          rows
              .where((r) => r['last'] == false && r['confidence'] == 'sure')
              .length,
        ),
      );
    }
    out.sort((a, b) {
      int priority(TopicResult x) => x.misconceptions >= 2
          ? 0
          : x.established && x.rate < .70
          ? 1
          : !x.established
          ? 2
          : 3;
      final order = priority(a).compareTo(priority(b));
      return order != 0 ? order : a.rate.compareTo(b.rate);
    });
    return out;
  }

  TopicResult? get focus => results
      .where((r) => r.misconceptions >= 2 || r.established && r.rate < .70)
      .firstOrNull;
  List<String> chapterFor(String topic) {
    final byChapter = <String, List<String>>{};
    for (final id in bank.topics[topic] ?? <String>[]) {
      final q = bank.items[id]!;
      (byChapter[jsonEncode([q['volumeId'], chapter(q)])] ??= []).add(id);
    }
    int weight(List<String> ids) =>
        ids.length +
        ids.where((id) => record(id)?['last'] == false).length * 10;
    return (byChapter.values.toList()
              ..sort((a, b) => weight(b).compareTo(weight(a))))
            .firstOrNull ??
        [];
  }

  List<String> targeted(
    String topic, {
    int count = 8,
    bool unseenOnly = false,
  }) {
    final pool = List<String>.from(bank.topics[topic] ?? [])..shuffle(random);
    final unseen = pool.where(fresh);
    if (unseenOnly) return bank.distinct(unseen).take(count).toList();
    return bank
        .distinct([
          ...pool.where((id) => record(id)?['last'] == false).take(3),
          ...unseen,
          ...pool,
        ])
        .take(count)
        .toList();
  }

  List<String> daily(int count, {bool finalWeek = false}) {
    final pool = bank.items.keys.toList()..shuffle(random);
    final weak = results
        .where((t) => t.established && t.rate < .70 || t.misconceptions >= 2)
        .map((t) => t.name)
        .toSet();
    final mistakes = pool.where((id) => record(id)?['last'] == false);
    final risk = pool.where(
      (id) => weak.contains(bank.labels[id]) && fresh(id),
    );
    final known = results.map((r) => r.name).toSet();
    final untested = pool.where((id) => !known.contains(bank.labels[id]));
    final strong = results
        .where((r) => r.established && r.rate >= .85)
        .map((r) => r.name)
        .toSet();
    final selected = <String>[], used = <String>{};
    void add(Iterable<String> values, int n) {
      for (final id in values) {
        if (n <= 0 || selected.length >= count) break;
        if (used.add(bank.groups[id]!)) {
          selected.add(id);
          n--;
        }
      }
    }

    if (finalWeek) {
      add(mistakes, (count * .5).ceil());
      add(due, count);
      add(risk, count);
    } else {
      add(due, (count * .3).round());
      add(risk.followedBy(mistakes), (count * .4).round());
      add(untested, (count * .2).round());
      add(
        pool.where((id) => strong.contains(bank.labels[id])),
        (count * .1).round(),
      );
    }
    add(due, count);
    add(pool.where(fresh), count);
    add(pool, count);
    return selected..shuffle(random);
  }

  List<String> mock(int count) {
    final buckets =
        bank.topics.values.map((ids) => List.of(ids)..shuffle(random)).toList()
          ..shuffle(random);
    final order = <String>[];
    while (buckets.isNotEmpty && order.length < bank.items.length) {
      for (final b in buckets) {
        if (b.isNotEmpty) order.add(b.removeLast());
      }
      buckets.removeWhere((b) => b.isEmpty);
    }
    return bank.distinct(order).take(count).toList()..shuffle(random);
  }
}

DateTime pakistanDay([DateTime? at]) {
  final d = (at ?? DateTime.now()).toUtc().add(const Duration(hours: 5));
  return DateTime.utc(d.year, d.month, d.day);
}

String dayKey(DateTime date) => date.toIso8601String().split('T').first;
