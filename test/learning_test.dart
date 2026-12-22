import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:szabmu_mcq_bank/cache_service.dart';
import 'package:szabmu_mcq_bank/learning.dart';
import 'package:szabmu_mcq_bank/study_store.dart';
import 'package:szabmu_mcq_bank/quiz/bank_requirements.dart';
import 'package:szabmu_mcq_bank/quiz/quiz_helpers.dart';

RowData question(int i, {String volume = 'book', String topic = 'Airway'}) => {
  'id': 'Q$i',
  'volumeId': volume,
  'clinicalTopic': topic,
  'question': 'Practice $i?',
  'options': ['First', 'Second'],
  'answer': 'A',
  'chapterSource': i < 11 ? 'Equipment' : 'Monitoring',
};

void main() {
  final bank = QuestionIndex([
    for (var i = 1; i <= 80; i++)
      question(i, topic: i < 30 ? 'Airway' : 'Pain'),
  ]);
  final keys = bank.items.keys.toList();
  test(
    'identities include volume, edits invalidate drafts and graphs distinguish otherwise identical cases',
    () {
      final q = question(1);
      expect(questionId(q), isNot(questionId(question(1, volume: 'second'))));
      final draft = Session('Paper', [keys.first], bank);
      expect(
        draft.compatible(
          QuestionIndex([
            {...q, 'answer': 'B'},
          ]),
        ),
        isFalse,
      );
      final different = QuestionIndex([
        q,
        question(1, volume: 'second'),
        {
          ...question(1, volume: 'fig1'),
          'imageUrl': 'data:image/png;base64,YQ==',
        },
        {
          ...question(1, volume: 'fig2'),
          'imageUrl': 'data:image/png;base64,Yg==',
        },
      ]);
      expect(different.distinct(different.items.keys), hasLength(3));
      expect(RevisionPlan(different, {}).mock(10), hasLength(3));
    },
  );
  test(
    'old remote placeholders, absent diagrams and uncorrected doses stay out of rotation',
    () {
      for (final n in [193, 194, 198, 227, 341]) {
        final q = question(n, volume: 'cyprian');
        expect(
          eligible({...q, 'image': 'https://example.invalid/removed.png'}),
          isFalse,
        );
        expect(
          eligible({...q, 'imageUrl': 'data:image/png;base64,YQ=='}),
          isTrue,
        );
        expect(eligible(question(n)), isTrue);
      }
      final q = question(220, volume: 'cyprian');
      expect(eligible(q), isFalse);
      expect(eligible({...q, 'revision': 'mendonca-pdf-1'}), isTrue);
      expect(
        eligible({
          ...question(231, volume: 'cyprian'),
          'revision': 'mendonca-pdf-1',
        }),
        isFalse,
      );
      expect(eligible({...question(1), 'withdrawn': true}), isFalse);
      expect(
        eligible({
          ...question(1),
          'options': ['one', 'one'],
          'answer': 'one',
        }),
        isFalse,
      );
    },
  );
  test('revision sets and mocks are distinct and include both topics', () {
    final p = RevisionPlan(bank, {}, random: Random(7));
    final mock = p.mock(50);
    expect(mock.toSet(), hasLength(50));
    expect(mock.where((id) => bank.labels[id] == 'Pain'), hasLength(25));
    expect(p.daily(15).toSet(), hasLength(15));
    expect(p.daily(120, finalWeek: true).toSet(), hasLength(80));
  });
  test('PKT date rollover and recall intervals', () {
    expect(dayKey(pakistanDay(DateTime.utc(2027, 1, 1, 19))), '2027-01-02');
    expect(
      nextInterval(
        correct: false,
        confidence: 'sure',
        previous: 30,
        seconds: 60,
      ),
      1,
    );
    expect(
      nextInterval(
        correct: true,
        confidence: 'guess',
        previous: 7,
        seconds: 60,
      ),
      2,
    );
    expect(
      nextInterval(correct: true, confidence: 'sure', previous: 7, seconds: 60),
      14,
    );
  });
  group('offline device', () {
    late Directory temp;
    late StudyStore store;
    setUp(() async {
      temp = await Directory.systemTemp.createTemp('revision-test');
      Hive.init(temp.path);
      await Hive.openBox(CacheService.boxName);
      CacheService.invalidateIndex();
      store = StudyStore('first', guest: true);
    });
    tearDown(() async {
      store.dispose();
      await Hive.close();
      await temp.delete(recursive: true);
    });
    test(
      'resumes deadlines, answers, skips and confidence only for this user',
      () async {
        final s = Session(
          'Timed',
          keys.take(3).toList(),
          bank,
          minutes: 5,
          at: 1000,
        );
        s.position = 1;
        s.answers[keys[0]] = 'First';
        s.confidence[keys[0]] = 'guess';
        s.skipped.add(keys[1]);
        await store.checkpoint(s);
        await store.toggle(keys[0]);
        final other = StudyStore('other', guest: true);
        expect(other.recent, isEmpty);
        expect(other.saved, isEmpty);
        other.dispose();
        final fresh = StudyStore('first', guest: true);
        final pending = fresh.recent.single;
        expect(pending.remaining(61000), 240);
        expect(pending.remaining(400000), 0);
        expect(pending.position, 1);
        expect(pending.answers, s.answers);
        expect(pending.confidence, s.confidence);
        expect(pending.skipped, s.skipped);
        final row = await fresh.finish(pending, bank);
        expect(row['score'], 1);
        expect(row['skipped'], 2);
        expect(fresh.lastMock, keys.sublist(1, 3));
        expect(fresh.records, hasLength(1));
        await fresh.finish(pending, bank);
        expect(fresh.history, hasLength(1));
        expect(fresh.recent, isEmpty);
        fresh.dispose();
      },
    );
    test(
      'first attempts survive retries and a delayed review is measured separately',
      () async {
        final at = DateTime.utc(2027, 1, 1).millisecondsSinceEpoch;
        for (var start in [0, 5]) {
          final s = Session('Set', keys.sublist(start, start + 5), bank);
          for (final id in s.keys) {
            s.answers[id] = 'Second';
          }
          await store.finish(s, bank, at: at);
          if (start == 0)
            expect(RevisionPlan(bank, store.records).focus, isNull);
        }
        final p = RevisionPlan(bank, store.records, at: at + 86400000);
        expect(p.focus?.name, 'Airway');
        expect(p.due, hasLength(10));
        expect(chapter(bank.items[p.chapterFor('Airway').first]!), 'Equipment');
        expect(p.targeted('Airway').where(p.fresh), hasLength(5));
        for (final delay in [60000, 259200000]) {
          final retry = Session('Retry', [keys.first], bank);
          retry.answers[keys.first] = 'First';
          await store.finish(retry, bank, at: at + delay);
          final t = RevisionPlan(bank, store.records).focus!;
          expect(t.correct, 0);
          expect(t.retained, delay < 86400000 ? 0 : 1);
        }
        expect(store.dirty, isFalse);
      },
    );
    test(
      'a damaged local import fails before updating the previous edition',
      () async {
        await CacheService.installBundle({
          'book': [question(1)],
        }, 1);
        final damaged = {
          'book': [
            {...question(1), 'imageUrl': 'data:image/png;base64,YQ=='},
          ],
        };
        await expectLater(
          CacheService.importBytes(utf8.encode(jsonEncode(damaged))),
          throwsFormatException,
        );
        expect(figure(CacheService.bank.items.values.single), isEmpty);
        expect(CacheService.imported, isFalse);
      },
    );
    test(
      'complete local import may replace the two sample preview rows',
      () async {
        await CacheService.importBytes(
          await File('scripts/preview_bank.json').readAsBytes(),
          localImport: false,
        );
        await CacheService.importBytes(
          utf8.encode(
            jsonEncode({
              'book': [question(1)],
            }),
          ),
        );
        expect(CacheService.bank.items.length, 1);
        expect(CacheService.imported, isTrue);
      },
    );
    final path = Platform.environment['REVIEWED_BANK_PATH'];
    if (path != null)
      test(
        'private reviewed bundle survives storage and all embedded figures decode',
        () async {
          await CacheService.importBytes(await File(path).readAsBytes());
          final index = CacheService.bank;
          expect(index.items, hasLength(6325));
          expect(index.excluded, 0);
          const approvedKeys = {
            'cyprian/Q137': 'D',
            'cyprian/Q231': 'B',
            'rakesh/Q47': 'B',
            'rakesh/Q58': 'D',
            'rakesh/Q134': 'D',
            'lippincott/UIpvmTRrfphbuiCWTcq6': 'A',
            'lippincott/yP1EKVKzDhTA046iiztx': 'D',
            'lippincott/dvdGM645ufyBE72BWOR0': 'C',
          };
          expect(approvedKeys.keys.toSet(), requiresClinicalRevision);
          for (final entry in approvedKeys.entries) {
            final q = index.items[jsonEncode(entry.key.split('/'))]!;
            expect(q['revision'], clinicalRevision);
            final options = QuizHelpers.extractOptions(q);
            final key = QuizHelpers.getFullCorrectAnswer(q, options);
            expect(key, startsWith(entry.value + ') '), reason: entry.key);
            expect(options.where((o) => QuizHelpers.isAnswerCorrect(o, key)), [
              key,
            ]);
          }
          expect(
            index.items.values.where((q) => figure(q).isNotEmpty).length,
            greaterThanOrEqualTo(124),
          );
          expect(
            index.items.keys.where(
              (id) => index.items[id]!['volumeId'] == 'cyprian',
            ),
            hasLength(360),
          );
          expect(RevisionPlan(index, {}).mock(100), hasLength(100));
        },
      );
  });
}
