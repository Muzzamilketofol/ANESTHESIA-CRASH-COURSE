import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:szabmu_mcq_bank/cache_service.dart';
import 'package:szabmu_mcq_bank/quiz/quiz_helpers.dart';
import 'package:szabmu_mcq_bank/quiz/bank_requirements.dart';

void main() {
  late Directory temp;
  late Box box;
  final row = {
    'id': 'Q47',
    'question': 'Old stem',
    'options': ['A', 'B'],
    'answer': 'A',
  };
  final updated = {...row, 'question': 'New stem'};
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('study-test');
    Hive.init(temp.path);
    box = await Hive.openBox(CacheService.boxName);
    await CacheService.installBundle({
      'book': [row],
    }, 2);
  });
  tearDown(() async {
    await Hive.close();
    await temp.delete(recursive: true);
  });

  test(
    'invalid, incomplete and outdated downloads keep the old bank and version',
    () async {
      for (final data in [
        <String, dynamic>{},
        {
          'book': [updated],
          'other': [],
        },
        {
          'other': [updated],
        },
        {
          'book': [updated, updated],
        },
        {
          'book': [
            {...updated, 'id': 'other'},
          ],
        },
        {
          'book': [
            {...updated, 'question': ''},
          ],
        },
      ]) {
        await expectLater(
          CacheService.installBundle(data, 3),
          throwsFormatException,
        );
      }
      await expectLater(
        CacheService.installBundle({
          'book': [updated],
        }, 1),
        throwsFormatException,
      );
      await CacheService.saveQuestions('book', []);
      expect(
        CacheService.getCachedQuestions('book').single['question'],
        'Old stem',
      );
      expect(box.get('bundle_version'), 2);
    },
  );

  test('bank and version survive closing and reopening storage', () async {
    await CacheService.installBundle({
      'book': [updated],
      'other': [row],
    }, 3);
    await box.close();
    box = await Hive.openBox(CacheService.boxName);
    expect(box.get('bundle_version'), 3);
    expect(CacheService.getCachedQuestions('book').single, {
      ...updated,
      'volumeId': 'book',
    });
    expect(
      CacheService.getCachedQuestions('other').single['question'],
      'Old stem',
    );
  });

  test('only revised clinical records are released, unless withdrawn', () {
    expect(requiresClinicalRevision, hasLength(8));
    for (final source in requiresClinicalRevision) {
      final parts = source.split('/');
      final old = <String, dynamic>{'volumeId': parts.first, 'id': parts.last};
      final updated = {...old, 'revision': clinicalRevision};
      expect(QuizHelpers.pendingReview(old), isTrue, reason: source);
      expect(
        QuizHelpers.pendingReview({...old, 'revision': 'lippincott-pdf-1'}),
        isTrue,
      );
      expect(QuizHelpers.pendingReview(updated), isFalse, reason: source);
      expect(
        QuizHelpers.pendingReview({...updated, 'withdrawn': true}),
        isTrue,
      );
      expect(QuizHelpers.pendingReview({...old, 'volumeId': 'james'}), isFalse);
    }
  });

  test('review hold is scoped by volume, including legacy bookmarks', () {
    for (final id in ['Q47', 'Q58', 'Q134']) {
      expect(
        QuizHelpers.pendingReview({'volumeId': 'rakesh', 'id': id}),
        isTrue,
      );
      expect(
        QuizHelpers.pendingReview({'volumeId': 'james', 'id': id}),
        isFalse,
      );
    }
    expect(
      QuizHelpers.pendingReview({
        'question':
            '28. A 49-year-old woman with a history of brittle asthma...',
      }),
      isTrue,
    );
    expect(
      QuizHelpers.pendingReview({'volumeId': 'rakesh', 'id': 'Q48'}),
      isFalse,
    );
  });
}
