import 'dart:convert';
import 'dart:io';

import '../lib/quiz/quiz_helpers.dart';

typedef Question = Map<String, dynamic>;

final _space = RegExp(r'\s+');
final _optionLabel = RegExp(r'^\(?[A-E]\s*[).:]\s*', caseSensitive: false);
final _questionNumber = RegExp(r'^Q?\d+[.):]\s+', caseSensitive: false);
final _embeddedOption = RegExp(
  r'(?:\r?\n|\\n)\s*\(?[A-E][).:]\s+',
  caseSensitive: false,
);
final _embeddedStem = RegExp(r'\s{2,}\d{1,3}\.\s{2,}[A-Z][a-z]+\s');
final _contextOnlyStem = RegExp(
  r'^(?:the most likely diagnosis is|treatment (?:typically )?includes (?:all of the following except|which one of the following))[?.:]?$',
);
final _figureReference = RegExp(
  r'\b(?:shown (?:in (?:the )?)?(?:figure|diagram|image|radiograph)|shown (?:above|below)|see (?:figure|fig\.|diagram|image|radiograph)|the following (?:image|diagram|radiograph))\b',
  caseSensitive: false,
);
final _answerCue = RegExp(
  r'\b(?:correct (?:answer|option|response)\s*(?:is\s*:|is|:)|answer\s*:)[ \t]*\(?([A-E])\)?(?=[).:]|\s*$)',
  caseSensitive: false,
  multiLine: true,
);

String _normalize(String text) =>
    text.replaceAll(_space, ' ').trim().toLowerCase();

String _stem(Question question) => _normalize(
  (question['question'] ?? question['q'] ?? '').toString().trim().replaceFirst(
    _questionNumber,
    '',
  ),
);

String _optionText(String option) =>
    option.trim().replaceFirst(_optionLabel, '').replaceAll(_space, ' ').trim();

String _signature(List<String> options) =>
    jsonEncode(options.map(_optionText).toList()..sort());

class SourceQuestion {
  SourceQuestion(this.reference, this.chapter, Question question)
    : stem = _stem(question),
      options = QuizHelpers.extractOptions(question),
      answer = QuizHelpers.getFullCorrectAnswer(
        question,
        QuizHelpers.extractOptions(question),
      );

  final String reference;
  final String chapter;
  final String stem;
  final List<String> options;
  final String answer;

  bool get hasValidAnswer =>
      options.any((option) => QuizHelpers.isAnswerCorrect(option, answer));
}

void main(List<String> args) {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln(
      'Usage from repository root: dart scripts/audit_bundle.dart path/to/database_bundle.json [staged_bundle.json]',
    );
    exitCode = 64;
    return;
  }

  final bundle =
      jsonDecode(File(args.first).readAsStringSync()) as Map<String, dynamic>;
  final stagedFile = args.length == 2 ? File(args[1]) : null;
  if (stagedFile != null && stagedFile.existsSync()) {
    stderr.writeln('Choose a new output path for the staged bundle.');
    exitCode = 73;
    return;
  }
  final stagedCorrections = <Map<String, dynamic>>[];
  final volumeSummaries = <String, dynamic>{};
  final findings = <Map<String, dynamic>>[];

  for (final MapEntry(key: volume, value: data) in bundle.entries) {
    final questions = (data as List).cast<Question>();
    final byStem = <String, List<SourceQuestion>>{};
    final byOptions = <String, List<SourceQuestion>>{};
    final sourceFolder = Directory('source_mcqs/book_jsons/$volume');
    final sourceFiles = sourceFolder.existsSync()
        ? sourceFolder
              .listSync()
              .whereType<File>()
              .where((file) => file.path.endsWith('.json'))
              .toList()
        : <File>[];
    final parsedFile = {
      'lippincott': 'lippincott_parsed.json',
      'mcgraw_hill': 'mcgraw_parsed.json',
    }[volume];
    if (parsedFile != null) sourceFiles.add(File(parsedFile));
    sourceFiles.sort((a, b) => a.path.compareTo(b.path));
    for (final file in sourceFiles) {
      final source = jsonDecode(
        file.readAsStringSync().replaceFirst('\ufeff', ''),
      );
      final items = (source is List ? source : source['questions']) as List;
      for (final (index, item) in items.cast<Question>().indexed) {
        final chapter =
            item['chapterSource'] ??
            (source is Map ? source['chapterTitle'] : null) ??
            file.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), '');
        final row = SourceQuestion(
          '${file.path}#${index + 1}',
          _normalize(chapter.toString()),
          item,
        );
        if (row.stem.isEmpty || row.options.length < 2 || !row.hasValidAnswer) {
          continue;
        }
        byStem.putIfAbsent(row.stem, () => []).add(row);
        byOptions.putIfAbsent(_signature(row.options), () => []).add(row);
      }
    }

    final duplicateMatches = <String, List<String>>{};
    for (final (index, question) in questions.indexed) {
      final id = (question['id'] ?? 'row ${index + 1}').toString();
      final stem = _stem(question);
      final options = QuizHelpers.extractOptions(question);
      final answer = QuizHelpers.getFullCorrectAnswer(question, options);
      final signature = _signature(options);
      final flags = <String>[];
      final matches = byStem[stem] ?? [];
      final agreeingOptions = matches
          .where((row) => _signature(row.options) == signature)
          .toList();
      final exactOptionSources = byOptions[signature] ?? [];

      void flag(bool condition, String issue) {
        if (condition) flags.add(issue);
      }

      flag(stem.isEmpty, 'missing_stem');
      flag(options.length < 2, 'too_few_options');
      flag(
        options.map(_optionText).any((option) => option.isEmpty),
        'blank_option',
      );
      flag(
        options.map(_optionText).toSet().length != options.length,
        'duplicate_option_text',
      );
      flag(
        !options.any((option) => QuizHelpers.isAnswerCorrect(option, answer)),
        'unscorable_answer',
      );
      flag(options.any(_embeddedOption.hasMatch), 'embedded_option_label');
      flag(
        options.any(_embeddedStem.hasMatch),
        'possible_second_stem_in_option',
      );
      flag(_contextOnlyStem.hasMatch(stem), 'stem_missing_shared_context');
      flag(
        _figureReference.hasMatch(stem) &&
            (question['imageUrl'] ?? '').toString().trim().isEmpty,
        'referenced_figure_missing',
      );
      flag(
        matches.isNotEmpty && agreeingOptions.isEmpty,
        'options_differ_from_same_stem_source',
      );
      final sourceAnswers = agreeingOptions
          .map((row) => _optionText(row.answer))
          .toSet();
      flag(sourceAnswers.length > 1, 'source_answer_conflict');
      flag(
        sourceAnswers.length == 1 &&
            !sourceAnswers.contains(_optionText(answer)),
        'answer_differs_from_source',
      );
      flag(
        options.length >= 4 &&
            matches.isEmpty &&
            exactOptionSources.map((row) => row.stem).toSet().length == 1,
        'same_options_different_source_stem',
      );

      final cue = _answerCue.firstMatch(
        (question['explanation'] ?? '').toString(),
      );
      final label = _optionLabel.firstMatch(answer)?.group(0);
      if (cue != null && label != null) {
        flag(
          !label.toUpperCase().contains(cue.group(1)!.toUpperCase()),
          'explanation_disagrees_with_key',
        );
      }
      if (stem.isNotEmpty) {
        duplicateMatches
            .putIfAbsent(jsonEncode([stem, signature]), () => [])
            .add(id);
      }
      if (stagedFile != null &&
          question['id'] != null &&
          flags.contains('unscorable_answer') &&
          (options.isEmpty ||
              options.map(_optionText).toSet().length == options.length)) {
        final chapter = _normalize(
          (question['chapterSource'] ?? '').toString(),
        );
        final candidates = (options.isEmpty ? matches : agreeingOptions)
            .where((row) => row.chapter == chapter)
            .toList();
        final candidateKeys = candidates
            .map(
              (row) => jsonEncode([
                _signature(row.options),
                _optionText(row.answer),
              ]),
            )
            .toSet();
        if (candidateKeys.length == 1) {
          final candidate = candidates.first;
          final correctedOptions = options.isEmpty
              ? candidate.options
              : options;
          final matchingAnswers = correctedOptions
              .where(
                (option) =>
                    _optionText(option) == _optionText(candidate.answer),
              )
              .toList();
          if (matchingAnswers.length == 1) {
            if (options.isEmpty) question['options'] = correctedOptions;
            question['correctAnswer'] = matchingAnswers.single;
            stagedCorrections.add({
              'volume': volume,
              'chapter': question['chapterSource'],
              'id': id,
              'restoredOptions': options.isEmpty,
              'sourceReferences': candidates
                  .map((row) => row.reference)
                  .toList(),
            });
          }
        }
      }
      if (flags.isEmpty) continue;
      findings.add({
        'volume': volume,
        'chapter': question['chapterSource'],
        'id': id,
        'flags': flags,
        'sourceReferences': (matches.isNotEmpty ? matches : exactOptionSources)
            .map((row) => row.reference)
            .toSet()
            .toList(),
      });
    }
    final counts = <String, int>{};
    final volumeFindings = findings
        .where((row) => row['volume'] == volume)
        .toList();
    for (final row in volumeFindings) {
      for (final flag in row['flags'] as List<String>) {
        counts.update(flag, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    volumeSummaries[volume] = {
      'questions': questions.length,
      'flaggedQuestions': volumeFindings.length,
      'counts': counts,
      'duplicateQuestionGroups': duplicateMatches.values
          .where((ids) => ids.length > 1)
          .toList(),
    };
  }

  stagedFile?.writeAsStringSync(jsonEncode(bundle));
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'questions': volumeSummaries.values.fold<int>(
        0,
        (total, volume) => total + (volume['questions'] as int),
      ),
      'flaggedQuestions': findings.length,
      'volumes': volumeSummaries,
      'findings': findings,
      'stagedCorrections': stagedCorrections,
    }),
  );
}
