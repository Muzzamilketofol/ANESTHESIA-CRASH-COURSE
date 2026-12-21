import 'bank_requirements.dart';

class QuizHelpers {
  // Tandon PDF pp. 94/125, 97/127 and 241/268. Keys conflict with
  // rationales or overlapping options. Preserve source IDs for later review.
  static bool pendingReview(Map<String, dynamic> question) {
    const stems = {
      'Q47':
          'You are called to the A&E department to assist in the resuscitation',
      'Q58': 'A 49-year-old woman with a history of brittle asthma',
      'Q134':
          'A 70-year-old man is brought to A&E following a collapse at home',
    };
    final volume = question['volumeId'];
    final source = "$volume/${question['id']}";
    if (question['withdrawn'] == true) return true;
    if (requiresPaperCorrection.contains(source) &&
        question['revision'] != 'mcgraw-paper-1')
      return true;
    if (requiresFigure.contains(source) &&
        !(question['imageUrl'] ?? '').toString().startsWith('data:image/')) {
      return true;
    }
    // Keep old downloads with known unit, key or truncation errors out of scoring.
    if (volume == 'cyprian') {
      final id = question['id'];
      if (const {'Q137', 'Q231'}.contains(id)) return true;
      if (const {
            'Q220',
            'Q233',
            'Q256',
            'Q268',
            'Q296',
            'Q337',
            'Q360',
          }.contains(id) &&
          question['revision'] != 'mendonca-pdf-1')
        return true;
    }
    if (volume != null && volume != 'rakesh') return false;
    if (volume == 'rakesh' && stems.containsKey(question['id'])) return true;
    // Older bookmarks may have no volume or document ID.
    final text = (question['question'] ?? question['q'] ?? '').toString();
    return stems.values.any(text.contains);
  }

  /// Extracts and normalizes options across all legacy and modern schemas:
  /// - List of Maps (with 'text' / 'letter' / 'isCorrect')
  /// - Map of options (keys 'a', 'b', 'c', 'd')
  /// - String with regex delimiters ('A)', 'B.', or newlines)
  /// - Legacy keys ('optiona', 'opt1', 'choicea', etc.)
  static List<String> extractOptions(Map<String, dynamic> currentQ) {
    List<String> options = [];

    Map<String, dynamic> lowerKeysMap = {};
    currentQ.forEach((key, value) {
      lowerKeysMap[key.toLowerCase().replaceAll(RegExp(r'[\s_]+'), '')] = value;
    });

    final rawOptions = lowerKeysMap['options'] ?? _legacyOptionList(currentQ);

    if (rawOptions is Iterable) {
      for (var e in rawOptions) {
        if (e is Map) {
          if (e.containsKey('text') && e['text'] != null) {
            String letterPrefix = e.containsKey('letter') && e['letter'] != null
                ? '${e['letter'].toString().trim().toUpperCase()}) '
                : '';
            options.add('$letterPrefix${e['text'].toString().trim()}');
          } else {
            String longestString = "";
            for (var val in e.values) {
              if (val.toString().trim().length > longestString.length) {
                longestString = val.toString().trim();
              }
            }
            options.add(longestString);
          }
        } else {
          options.add(e.toString().trim());
        }
      }
    } else if (rawOptions is Map) {
      var sortedKeys = rawOptions.keys.toList()..sort();
      for (var key in sortedKeys) {
        options.add(
          '${key.toString().toUpperCase()}) ${rawOptions[key].toString().trim()}',
        );
      }
    } else if (rawOptions is String) {
      if (rawOptions.contains(RegExp(r'[A-E][\)\.]'))) {
        var parts = rawOptions.split(RegExp(r'(?=[A-E][\)\.])'));
        options.addAll(parts.map((e) => e.trim()).where((e) => e.isNotEmpty));
      } else {
        var parts = rawOptions.split('\n');
        options.addAll(parts.map((e) => e.trim()).where((e) => e.isNotEmpty));
      }
    }

    if (options.isEmpty) {
      // Legacy extraction fallbacks
      List<String> possibleKeys = ['a', 'b', 'c', 'd', 'e'];
      for (var k in possibleKeys) {
        var val =
            lowerKeysMap['option$k'] ??
            lowerKeysMap['opt$k'] ??
            lowerKeysMap['choice$k'] ??
            lowerKeysMap[k];
        if (val != null && val.toString().trim().isNotEmpty) {
          options.add(val.toString().trim());
        }
      }

      List<String> numKeys = ['1', '2', '3', '4', '5'];
      if (options.isEmpty) {
        for (var k in numKeys) {
          var val =
              lowerKeysMap['option$k'] ??
              lowerKeysMap['choice$k'] ??
              lowerKeysMap[k];
          if (val != null && val.toString().trim().isNotEmpty) {
            options.add(val.toString().trim());
          }
        }
      }

      if (options.isEmpty && lowerKeysMap['choices'] is Iterable) {
        for (var c in lowerKeysMap['choices']) {
          options.add(c.toString().trim());
        }
      }
    }

    return options;
  }

  static Iterable<dynamic>? _legacyOptionList(Map<String, dynamic> question) {
    final answers = question['answers'];
    if (answers is Iterable) return answers;
    final options = question['a'];
    return options is Iterable ? options : null;
  }

  /// Resolves the full correct answer string from question metadata
  static String getFullCorrectAnswer(
    Map<String, dynamic> q,
    List<String> options,
  ) {
    final rawOptions = q['options'] ?? _legacyOptionList(q);
    if (rawOptions is Iterable) {
      for (final e in rawOptions) {
        if (e is Map && (e['isCorrect'] ?? e['correct']).toString() == 'true') {
          if (e.containsKey('text') && e['text'] != null) {
            String letterPrefix = e.containsKey('letter') && e['letter'] != null
                ? '${e['letter'].toString().trim().toUpperCase()}) '
                : '';
            return '$letterPrefix${e['text'].toString().trim()}';
          }
        }
      }
    }

    Map<String, dynamic> lowerKeysMap = {};
    q.forEach((key, value) {
      lowerKeysMap[key.toLowerCase().replaceAll(RegExp(r'[\s_]+'), '')] = value;
    });

    String? rawAnswer;
    for (final key in ['correctanswer', 'answer', 'correct']) {
      final value = lowerKeysMap[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        rawAnswer = value;
        break;
      }
    }
    if (rawAnswer == null) return 'Unknown';
    final cleanAnswer = rawAnswer.toLowerCase();

    for (final option in options) {
      if (isAnswerCorrect(option, rawAnswer)) return option;
    }

    // Check if the answer is a numerical index (e.g., "1" meaning option B)
    if (int.tryParse(cleanAnswer) != null) {
      int idx = int.parse(cleanAnswer);
      if (idx >= 0 && idx < options.length) return options[idx];
    }

    // Extract a core letter (a, b, c, d, e) if it exists
    String letter = "";
    if (cleanAnswer.length == 1 && RegExp(r'[a-e]').hasMatch(cleanAnswer)) {
      letter = cleanAnswer;
    } else if (cleanAnswer.length == 2 &&
        RegExp(r'^[a-e][\.\)]$').hasMatch(cleanAnswer)) {
      letter = cleanAnswer[0];
    } else {
      var match = RegExp(
        r'(?:option|answer|correct)\s*[:\-]?\s*([a-e])\b',
      ).firstMatch(cleanAnswer);
      if (match != null) letter = match.group(1)!;
    }

    if (letter.isNotEmpty) {
      // 2. Prefix Match (e.g., "b" matches "B) Tachycardia")
      for (String opt in options) {
        String optLow = opt.toLowerCase().trim();
        if (optLow.startsWith('$letter.') || optLow.startsWith('$letter)')) {
          return opt;
        }
      }

      // 3. Index Match! (e.g., "b" -> index 1 -> Returns options[1])
      int index = letter.codeUnitAt(0) - 97; // 'a' = 97 in ASCII
      if (index >= 0 && index < options.length) {
        return options[index];
      }
    }

    // 4. Regex match for "A" matching "A) ..." or "A."
    for (String opt in options) {
      if (opt.toLowerCase().trim().startsWith('${cleanAnswer})') ||
          opt.toLowerCase().trim().startsWith('${cleanAnswer}.')) {
        return opt;
      }
    }

    return rawAnswer; // Fallback
  }

  /// Evaluates answer equality with whitespace & lowercase normalization
  static bool isAnswerCorrect(String userOption, String realCorrectOption) {
    String cleanUser = userOption
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String cleanReal = realCorrectOption
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleanUser == cleanReal;
  }
}
