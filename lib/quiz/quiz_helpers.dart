class QuizHelpers {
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

    var rawOptions = lowerKeysMap['options'] ?? currentQ['options'];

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
        options.add('${key.toString().toUpperCase()}) ${rawOptions[key].toString().trim()}');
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
        var val = lowerKeysMap['option$k'] ??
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
          var val = lowerKeysMap['option$k'] ??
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

  /// Resolves the full correct answer string from question metadata
  static String getFullCorrectAnswer(Map<String, dynamic> q, List<String> options) {
    var rawOptions = q['options'];
    if (rawOptions is Iterable) {
      for (var e in rawOptions) {
        if (e is Map && e['isCorrect']?.toString() == 'true') {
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

    String? rawAnswer =
        lowerKeysMap['correctanswer']?.toString() ?? lowerKeysMap['answer']?.toString();
    if (rawAnswer == null || rawAnswer.trim().isEmpty) return 'Unknown';
    String cleanAnswer = rawAnswer.trim().toLowerCase();

    // 1. Direct String Match
    for (String opt in options) {
      if (opt.toLowerCase().trim() == cleanAnswer) return opt;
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
    } else if (cleanAnswer.length == 2 && RegExp(r'^[a-e][\.\)]$').hasMatch(cleanAnswer)) {
      letter = cleanAnswer[0];
    } else {
      var match = RegExp(r'(?:option|answer|correct)\s*[:\-]?\s*([a-e])\b').firstMatch(cleanAnswer);
      if (match != null) letter = match.group(1)!;
    }

    if (letter.isNotEmpty) {
      // 2. Prefix Match (e.g., "b" matches "B) Tachycardia")
      for (String opt in options) {
        String optLow = opt.toLowerCase().trim();
        if (optLow.startsWith('$letter.') || optLow.startsWith('$letter)') || optLow.startsWith('$letter ')) {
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
    String cleanUser = userOption.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    String cleanReal = realCorrectOption.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleanUser == cleanReal;
  }
}
