// Run privately against a reviewed JSON bundle. Reports identifiers, never text.
import 'dart:convert';
import 'dart:io';
import '../lib/learning.dart';
import '../lib/quiz/bank_requirements.dart';
import '../lib/quiz/quiz_helpers.dart';

void main(List<String> args) {
  if (args.length != 1)
    throw ArgumentError('Pass the path to the complete JSON bank.');
  final bundle = jsonDecode(File(args.first).readAsStringSync()) as RowData;
  final rows = <RowData>[
    for (final v in bundle.entries)
      for (final q in v.value) {...q as RowData, 'volumeId': v.key},
  ];
  final index = QuestionIndex(rows);
  final invalid = <String>[],
      holds = <String>[],
      seen = <String>{},
      figures = <String>{};
  final scores = <String, int>{};
  for (final q in rows) {
    final id = "${q['volumeId']}/${q['id']}";
    if (!seen.add(id)) invalid.add('duplicate $id');
    final opts = QuizHelpers.extractOptions(q);
    final key = QuizHelpers.getFullCorrectAnswer(q, opts);
    if (opts.where((o) => QuizHelpers.isAnswerCorrect(o, key)).length != 1)
      invalid.add('answer $id');
    if (q['volumeId'] == 'cyprian') scores[q['id']] = opts.indexOf(key);
    if (figure(q).startsWith('data:image/')) {
      figures.add(id);
      if (base64Decode(figure(q).split(',').last).isEmpty)
        invalid.add('empty image $id');
    }
    if (!eligible(q)) {
      holds.add(id);
      if (q['withdrawn'] != true &&
          !(q['volumeId'] == 'rakesh' && QuizHelpers.pendingReview(q)))
        invalid.add('unexpected hold $id');
    }
  }
  final missing = requiresFigure.difference(figures).difference(holds.toSet());
  invalid.addAll(missing.map((id) => 'missing figure $id'));
  invalid.addAll(requiresPaperCorrection.difference(seen));
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'rows': rows.length,
      'available': index.items.length,
      'volumes': bundle.length,
      'figures': figures.length,
      'held': holds,
      'invalid': invalid,
      'cyprianOptionIndices': scores,
    }),
  );
  if (invalid.isNotEmpty) exitCode = 1;
}
