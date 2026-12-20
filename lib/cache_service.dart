import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class CacheService {
  static const String boxName = 'quiz_cache';
  static const String booksKey = 'cached_books';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(boxName);

    // Background sync check
    syncWithFirebase();
  }

  static Box get _box => Hive.box(boxName);

  // Books / Volumes caching
  static List<Map<String, dynamic>> getCachedBooks() {
    final data = _box.get(booksKey);
    if (data != null) {
      try {
        final List<dynamic> decoded = jsonDecode(data);
        return decoded.map((e) => e as Map<String, dynamic>).toList();
      } catch (e) {
        debugPrint('Error parsing cached books: $e');
      }
    }
    return [];
  }

  static Future<void> saveBooks(List<Map<String, dynamic>> books) async {
    final encoded = jsonEncode(books);
    await _box.put(booksKey, encoded);
  }

  // Question caching
  static String _getQuestionsKey(String volumeId) => 'questions_$volumeId';

  static List<Map<String, dynamic>> getCachedQuestions(String volumeId) {
    final data = _box.get(_getQuestionsKey(volumeId));
    if (data != null) {
      try {
        final List<dynamic> decoded = jsonDecode(data);
        return decoded.cast<Map<String, dynamic>>().map((q) {
          q['volumeId'] = volumeId;
          return q;
        }).toList();
      } catch (e) {
        debugPrint('Error parsing cached questions: $e');
      }
    }
    return [];
  }

  static Future<void> saveQuestions(
    String volumeId,
    List<Map<String, dynamic>> questions,
  ) async {
    if (questions.isEmpty) return;
    final encoded = jsonEncode(questions, toEncodable: _customEncoder);
    await _box.put(_getQuestionsKey(volumeId), encoded);
  }

  static Future<List<Map<String, dynamic>>> fetchBookQuestions(
    String volumeId, {
    Source source = Source.serverAndCache,
  }) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('mcq_volumes')
        .doc(volumeId)
        .collection('questions')
        .get(GetOptions(source: source));
    return snapshot.docs.map((doc) {
      final question = doc.data();
      question['id'] = doc.id;
      question['volumeId'] = volumeId;
      return question;
    }).toList();
  }

  static dynamic _customEncoder(dynamic item) {
    if (item is Timestamp) {
      return item.toDate().toIso8601String();
    }
    return item;
  }

  // Check version and sync
  static Future<void> syncWithFirebase() async {
    try {
      final configSnap = await FirebaseFirestore.instance
          .collection('config')
          .doc('db_version')
          .get();
      final serverVersion = configSnap.data()?['version'] ?? 1;

      final localVersion = _box.get('db_version', defaultValue: 0);

      if (serverVersion > localVersion) {
        const server = GetOptions(source: Source.server);
        final booksSnap = await FirebaseFirestore.instance
            .collection('library_books')
            .get(server);
        if (booksSnap.docs.isEmpty) return;
        final books = booksSnap.docs
            .map(
              (d) => {
                'id': d.id,
                'color': d.data()['colorHex'],
                'folder': d.data()['folder'],
                'chapters': d.data()['chapters'],
                'isHidden': d.data()['isHidden'] ?? false,
              },
            )
            .toList();
        // Library metadata and downloadable content have separate versions.
        await _box.putAll({
          booksKey: jsonEncode(books),
          'db_version': serverVersion,
        });
      }
    } catch (e) {
      debugPrint('Error syncing cache: $e');
    }
  }

  static Future<void> installBundle(
    Map<String, dynamic> bundle,
    int version,
  ) async {
    if (bundle.isEmpty ||
        version < _box.get('bundle_version', defaultValue: 0)) {
      throw const FormatException('Empty or outdated question bank');
    }
    final update = <String, dynamic>{'bundle_version': version};
    for (final entry in bundle.entries) {
      final rows = entry.value;
      if (entry.key.trim().isEmpty || rows is! List || rows.isEmpty) {
        throw const FormatException('Missing question data');
      }
      final ids = <String>{};
      for (final row in rows) {
        if (row is! Map ||
            row['id'] is! String ||
            row['id'].trim().isEmpty ||
            !ids.add(row['id']) ||
            (row['question'] ?? row['q'] ?? '').toString().trim().isEmpty) {
          throw const FormatException('Invalid or duplicate question');
        }
      }
      for (final old in getCachedQuestions(entry.key)) {
        if (!ids.contains(old['id'])) {
          throw const FormatException('Download would remove saved questions');
        }
      }
      update[_getQuestionsKey(entry.key)] = jsonEncode(rows);
    }
    for (final key in _box.keys.whereType<String>()) {
      if (key.startsWith('questions_') &&
          !update.containsKey(key) &&
          getCachedQuestions(key.substring('questions_'.length)).isNotEmpty) {
        throw const FormatException('Download would omit a saved book');
      }
    }
    // One Hive batch uses one IndexedDB transaction on web.
    await _box.putAll(update);
  }

  static Future<void> downloadDatabaseBundle() async {
    final config = await FirebaseFirestore.instance
        .collection('config')
        .doc('db_version')
        .get(const GetOptions(source: Source.server));
    final version = config.data()?['bundle_version'] ?? 0;
    final base = kIsWeb
        ? Uri.base
        : Uri.parse('https://anesthesiacrashcourse.web.app/');
    final uri = base
        .resolve('/database_bundle.json')
        .replace(queryParameters: {'v': version.toString()});
    final response = await http.get(uri).timeout(const Duration(minutes: 2));
    if (response.statusCode != 200) {
      throw Exception('Question download failed (HTTP ${response.statusCode})');
    }
    await installBundle(jsonDecode(utf8.decode(response.bodyBytes)), version);
  }

  static Future<bool> checkForBundleUpdate() async {
    try {
      final configSnap = await FirebaseFirestore.instance
          .collection('config')
          .doc('db_version')
          .get();
      final serverVersion = configSnap.data()?['bundle_version'] ?? 0;
      final localVersion = _box.get('bundle_version', defaultValue: 0);
      return serverVersion > localVersion;
    } catch (e) {
      debugPrint('Error checking for bundle update: $e');
      return false;
    }
  }
}
