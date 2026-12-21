import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'cache_service.dart';
import 'learning.dart';
import 'quiz/quiz_helpers.dart';

int get nowMs => DateTime.now().millisecondsSinceEpoch;
String newId() => '${nowMs}_${Random.secure().nextInt(1 << 30)}';
Map<String, RowData> _maps(dynamic rows) => {
  for (final e in (rows as Map? ?? {}).entries)
    e.key as String: Map<String, dynamic>.from(e.value),
};

class Session {
  final String id, title;
  final List<String> keys, versions;
  final int? deadline;
  final Map<String, String> answers = {}, confidence = {};
  final Map<String, int> seconds = {};
  final Set<String> skipped = {};
  int position = 0, updated;
  bool get mock => deadline != null;
  Session(this.title, this.keys, QuestionIndex bank, {int? minutes, int? at})
    : id = newId(),
      updated = at ?? nowMs,
      deadline = minutes == null ? null : (at ?? nowMs) + minutes * 60000,
      versions = keys.map((id) => bank.revisions[id]!).toList();
  Session.from(RowData data)
    : id = data['id'],
      title = data['title'],
      keys = List<String>.from(data['keys']),
      versions = List<String>.from(data['versions']),
      updated = data['updated'],
      deadline = data['deadline'] {
    position = data['position'];
    answers.addAll(Map<String, String>.from(data['answers']));
    confidence.addAll(Map<String, String>.from(data['confidence']));
    seconds.addAll(Map<String, int>.from(data['seconds']));
    skipped.addAll(List<String>.from(data['skipped']));
  }
  int remaining(int at) => max(0, ((deadline! - at) / 1000).ceil());
  bool compatible(QuestionIndex bank) =>
      keys.isNotEmpty &&
      keys.indexed.every(
        (entry) => versions[entry.$1] == bank.revisions[entry.$2],
      );
  RowData json() => {
    'id': id,
    'title': title,
    'keys': keys,
    'versions': versions,
    'position': position,
    'updated': updated,
    'deadline': deadline,
    'answers': answers,
    'confidence': confidence,
    'seconds': seconds,
    'skipped': skipped.toList(),
  };
}

class StudyStore extends ChangeNotifier {
  static const maxBackupsPerDay = 6;
  final String uid;
  final bool guest;
  final Box storage;
  String get _key => 'study_$uid';
  final Map<String, RowData> records = {};
  final List<RowData> history = [];
  final Map<String, Session> pending = {};
  final Set<String> saved = {};
  final Map<String, String> schedule = {};
  List<String> lastMock = [];
  String? exam;
  bool dirty = false, syncing = false, failed = false;
  int? backedUp;
  int _change = 0;
  Timer? _delay;
  bool _disposed = false;
  StudyStore(this.uid, {this.guest = false, Box? box})
    : storage = box ?? Hive.box(CacheService.boxName) {
    final data = jsonDecode(storage.get(_key, defaultValue: '{}'));
    records.addAll(_maps(data['records']));
    history.addAll(List<RowData>.from(data['history'] ?? []));
    saved.addAll(List<String>.from(data['saved'] ?? []));
    lastMock = List<String>.from(data['lastMock'] ?? []);
    schedule.addAll(Map<String, String>.from(data['schedule'] ?? {}));
    exam = data['exam'];
    dirty = data['dirty'] ?? false;
    backedUp = data['backedUp'];
    for (final key in storage.keys.whereType<String>().where(
      (k) => k.startsWith('draft_${uid}_'),
    )) {
      final draft = Session.from(jsonDecode(storage.get(key)));
      if (!history.any((h) => h['id'] == draft.id)) pending[draft.id] = draft;
    }
    if (dirty && !guest) _queue();
  }
  @override
  void dispose() {
    _disposed = true;
    _delay?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String get status => failed
      ? 'Device storage error · check free space'
      : guest
      ? 'Guest · saved on this device'
      : syncing
      ? 'Backing up…'
      : dirty
      ? 'Saved on device · backup pending'
      : backedUp == null
      ? 'Saved on this device'
      : 'Backed up ${DateTime.fromMillisecondsSinceEpoch(backedUp!).toLocal().toString().substring(0, 16)}';
  int? get daysLeft => exam == null
      ? null
      : DateTime.parse('${exam}T00:00:00Z').difference(pakistanDay()).inDays;
  bool get lastWeek => daysLeft != null && daysLeft! >= 0 && daysLeft! <= 7;
  int questionsFor(int minutes) {
    final times =
        records.values
            .map((r) => r['seconds'] as int)
            .where((s) => s >= 5 && s <= 300)
            .toList()
          ..sort();
    final pace = times.length < 5
        ? 60
        : (times[times.length ~/ 2] + 15).clamp(25, 180);
    return (minutes * 60 / pace).floor().clamp(1, 100);
  }

  List<Session> get recent =>
      pending.values.toList()..sort((a, b) => b.updated.compareTo(a.updated));
  Future<void> _write(Future<void> op) async {
    try {
      await op;
      failed = false;
    } catch (_) {
      failed = true;
    }
    _notify();
  }

  Future<void> checkpoint(Session s) {
    if (history.any((h) => h['id'] == s.id)) return Future.value();
    s.updated = nowMs;
    pending[s.id] = s;
    return _write(storage.put('draft_${uid}_${s.id}', jsonEncode(s.json())));
  }

  Future<void> discard(Session s) {
    pending.remove(s.id);
    return _write(storage.delete('draft_${uid}_${s.id}'));
  }

  Future<void> toggle(String id) {
    if (!saved.remove(id)) saved.add(id);
    return persist();
  }

  RowData _state() => {
    'records': records,
    'exam': exam,
    'schedule': schedule,
    'saved': saved.toList(),
    'lastMock': lastMock,
    'history': history,
    'dirty': dirty,
    'backedUp': backedUp,
  };
  Future<void> persist() {
    _change++;
    dirty = !guest;
    if (!guest) _queue();
    return _write(storage.put(_key, jsonEncode(_state())));
  }

  Future<void> reset() async {
    await storage.deleteAll(
      pending.keys.map((id) => 'draft_${uid}_$id').toList(),
    );
    pending.clear();
    records.clear();
    saved.clear();
    history.clear();
    lastMock = [];
    exam = null;
    schedule.clear();
    _delay?.cancel();
    dirty = false;
    backedUp = null;
    _change++;
    await storage.delete(_key);
    _notify();
  }

  Future<RowData> finish(Session s, QuestionIndex bank, {int? at}) async {
    final previous = history.where((h) => h['id'] == s.id).firstOrNull;
    if (previous != null) return previous;
    final time = at ?? nowMs;
    var score = 0, unanswered = 0;
    final wrong = <String>[];
    for (final id in s.keys) {
      final q = bank.items[id]!;
      final user = s.answers[id];
      if (user == null) {
        unanswered++;
        wrong.add(id);
        continue;
      }
      final correct = QuizHelpers.isAnswerCorrect(
        user,
        QuizHelpers.getFullCorrectAnswer(q, QuizHelpers.extractOptions(q)),
      );
      if (correct) {
        score++;
      } else {
        wrong.add(id);
      }
      final old = records[id]?['revision'] == bank.revisions[id]
          ? records[id]
          : null;
      final confidence = s.confidence[id] ?? 'normal';
      final elapsed = s.seconds[id] ?? 0;
      final interval = nextInterval(
        correct: correct,
        confidence: confidence,
        previous: old?['interval'] ?? 0,
        seconds: elapsed,
      );
      records[id] = {
        'revision': bank.revisions[id],
        'session': old?['session'] ?? s.id,
        'firstAt': old?['firstAt'] ?? time,
        'first': old?['first'] ?? correct,
        'last': correct,
        'confidence': confidence,
        'seconds': elapsed,
        'retest':
            old != null && time - old['firstAt'] >= Duration.millisecondsPerDay
            ? correct
            : old?['retest'],
        'at': time,
        'interval': interval,
        'due': time + interval * Duration.millisecondsPerDay,
      };
    }
    if (s.mock) lastMock = wrong;
    final summary = <String, dynamic>{
      'id': s.id,
      'title': s.title,
      'at': time,
      'score': score,
      'skipped': unanswered,
      'total': s.keys.length,
      'mock': s.mock,
    };
    history.insert(0, summary);
    if (history.length > 100) history.removeLast();
    await persist();
    if (!failed) await discard(s);
    return summary;
  }

  // One bounded recovery snapshot per installation. Detailed attempt history
  // stays on the device. Retrying a snapshot overwrites the same document.
  void _queue() {
    if (_disposed) return;
    _delay?.cancel();
    _delay = Timer(const Duration(seconds: 8), () => unawaited(backup()));
  }

  CollectionReference<RowData> get _backups => FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('revision_backups');
  Future<void> backup() async {
    if (guest || _disposed || syncing || !dirty || failed) return;
    final quota = 'backup_budget_$uid';
    final day = dayKey(pakistanDay());
    final budget = storage.get(quota);
    final count = budget?['day'] == day ? budget['count'] as int : 0;
    if (count >= maxBackupsPerDay) return;
    syncing = true;
    _notify();
    final change = _change;
    try {
      final device = storage.get('revision_device') ?? newId();
      await storage.putAll({
        'revision_device': device,
        quota: {'day': day, 'count': count + 1},
      });
      final payload = jsonEncode({
        'history': history.take(20).toList(),
        'saved': saved.toList(),
        'schedule': schedule,
        'exam': exam,
      });
      if (utf8.encode(payload).length > 180000) return;
      await _backups
          .doc(device)
          .set({'updated': FieldValue.serverTimestamp(), 'summary': payload})
          .timeout(const Duration(seconds: 15));
      if (change == _change) {
        dirty = false;
        backedUp = nowMs;
        await storage.put(_key, jsonEncode(_state()));
      } else if (dirty) {
        _queue();
      }
    } catch (_) {
      /* Keep the local snapshot for the next launch or explicit retry. */
    } finally {
      syncing = false;
      _notify();
    }
  }

  Future<bool> restore() async {
    if (guest) return false;
    final snap = await _backups
        .orderBy('updated', descending: true)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return false;
    final data = jsonDecode(snap.docs.first.data()['summary']);
    saved.addAll(List<String>.from(data['saved']));
    for (final h in List<RowData>.from(data['history'])) {
      if (!history.any((row) => row['id'] == h['id'])) history.add(h);
    }
    history.sort((a, b) => (b['at'] as int).compareTo(a['at']));
    if (history.length > 100) history.length = 100;
    exam ??= data['exam'];
    for (final e in Map<String, String>.from(data['schedule']).entries) {
      schedule.putIfAbsent(e.key, () => e.value);
    }
    await persist();
    return true;
  }
}
