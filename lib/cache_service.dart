import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'portal.dart' show edits, server;
import 'dart:convert';
import 'learning.dart';
import 'quiz/bank_requirements.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class CacheService {
  static const protected = bool.fromEnvironment('PROTECTED_BANK');
  static bool get managed =>
      _box.get('managed_release') == 'clinical-1' && !imported;
  static Future<void> reloadEdits() async {
    final last = _box.get('edit_watermark');
    final changes =
        await (last is int
                ? edits.where(
                    'updatedAt',
                    isGreaterThanOrEqualTo:
                        Timestamp.fromMillisecondsSinceEpoch(last),
                  )
                : edits)
            .get(server);
    int? latest;
    final groups = <String, Map<String, RowData>>{};
    for (final doc in changes.docs) {
      final d = doc.data();
      final changed = d['updatedAt'];
      if (changed is Timestamp &&
          changed.millisecondsSinceEpoch > (latest ?? 0)) {
        latest = changed.millisecondsSinceEpoch;
      }
      (groups[d['volume']] ??= {})[d['id']] = Map<String, dynamic>.from(
        d['patch'],
      );
    }
    for (final group in groups.entries) {
      final rows = getCachedQuestions(group.key);
      for (final row in rows) {
        final patch = group.value[row['id']];
        if (patch != null && eligible({...row, ...patch})) row.addAll(patch);
      }
      await saveQuestions(group.key, rows);
    }
    if (latest != null) await _box.put('edit_watermark', latest);
  }

  static const String boxName = 'quiz_cache';
  static const String booksKey = 'cached_books';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(boxName);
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
    invalidateIndex();
  }

  static QuestionIndex? _index;
  static QuestionIndex get bank => _index ??= QuestionIndex(
    _box.keys
        .whereType<String>()
        .where((key) => key.startsWith('questions_'))
        .expand(
          (key) => getCachedQuestions(key.substring('questions_'.length)),
        ),
  );
  static bool get complete => _box.containsKey('bundle_version');
  static int get version => _box.get('bundle_version', defaultValue: 0);
  static bool get imported => _box.get('imported', defaultValue: false);
  static DateTime? get installedAt =>
      DateTime.tryParse(_box.get('bank_date', defaultValue: ''));
  static void invalidateIndex() => _index = null;

  static dynamic _customEncoder(dynamic item) {
    if (item is Timestamp) {
      return item.toDate().toIso8601String();
    }
    return item;
  }

  static Future<void> installBundle(
    Map<String, dynamic> bundle,
    int version, {
    bool localImport = false,
  }) async {
    if (bundle.isEmpty ||
        version < _box.get('bundle_version', defaultValue: 0)) {
      throw const FormatException('Empty or outdated question bank');
    }
    final update = <String, dynamic>{
      'bundle_version': version,
      'imported': localImport,
      'bank_date': DateTime.now().toIso8601String(),
    };
    final catalogue = <Map<String, dynamic>>[];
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
      catalogue.add({
        'id': bookName(entry.key),
        'folder': entry.key,
        'chapters': rows.map((q) => chapter(q)).toSet().toList(),
      });
      update[_getQuestionsKey(entry.key)] = jsonEncode(rows);
    }
    final demo = getCachedQuestions('preview');
    final replacingDemo =
        (localImport || protected) &&
        !bundle.containsKey('preview') &&
        demo.length == 2 &&
        demo.map((q) => q['id']).toSet().containsAll(['sample-1', 'sample-2']);
    if (replacingDemo) update['questions_preview'] = '[]';
    for (final key in _box.keys.whereType<String>()) {
      if (key.startsWith('questions_') &&
          !update.containsKey(key) &&
          getCachedQuestions(key.substring('questions_'.length)).isNotEmpty) {
        throw const FormatException('Download would omit a saved book');
      }
    }
    // One Hive batch uses one IndexedDB transaction on web.
    update[booksKey] = jsonEncode(catalogue);
    await _box.putAll(update);
    invalidateIndex();
  }

  static DateTime? _checked;
  static int _latest = 0;
  static Future<bool> checkForBundleUpdate() async {
    final now = DateTime.now();
    if (_checked == null || now.difference(_checked!).inHours >= 6) {
      _checked = now;
      try {
        final config = await FirebaseFirestore.instance
            .collection('config')
            .doc('db_version')
            .get()
            .timeout(const Duration(seconds: 6));
        _latest = config.data()?['bundle_version'] ?? 0;
      } catch (_) {
        _checked = null;
      }
    }
    return _latest > version;
  }

  static Future<void> importBytes(
    List<int> bytes, {
    bool localImport = true,
    int? fetchedVersion,
  }) async {
    final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    for (final volume in data.keys) {
      final list = data[volume];
      for (final q in list as List) {
        final row = q as Map<String, dynamic>;
        final image = figure(row);
        if (image.startsWith('data:image/')) {
          final header = base64Decode(image.split(',').last);
          final png =
              header.length > 24 &&
              listEquals(header.take(8).toList(), [
                137,
                80,
                78,
                71,
                13,
                10,
                26,
                10,
              ]) &&
              listEquals(header.sublist(header.length - 8), [
                73,
                69,
                78,
                68,
                174,
                66,
                96,
                130,
              ]);
          final jpeg =
              header.length > 12 &&
              header[0] == 255 &&
              header[1] == 216 &&
              header[header.length - 2] == 255 &&
              header.last == 217;
          if (!png && !jpeg) throw const FormatException('Damaged figure');
        }
        if (localImport &&
            row['withdrawn'] != true &&
            !eligible({...row, 'volumeId': volume}) &&
            !(volume == 'rakesh' &&
                row['revision'] != clinicalRevision &&
                requiresClinicalRevision.contains("$volume/${row['id']}"))) {
          throw const FormatException('Incomplete review or invalid answer');
        }
        if (localImport &&
            (row['id'] is! String ||
                row['options'] == null &&
                    row['a'] == null &&
                    row['answers'] == null)) {
          throw const FormatException('Unexpected question format');
        }
      }
    }
    await installBundle(
      data,
      fetchedVersion ?? version,
      localImport: localImport,
    );
  }

  static Future<void> downloadDatabaseBundle() async {
    if (protected) {
      final token = await FirebaseAuth.instance.currentUser!.getIdToken();
      final parts = await Future.wait(
        List.generate(6, (i) async {
          final response = await http
              .get(
                Uri.base.resolve('/api/bank?part=$i'),
                headers: {'Authorization': 'Bearer $token'},
              )
              .timeout(const Duration(minutes: 2));
          if (response.statusCode != 200) throw Exception('Access unavailable');
          return response.bodyBytes;
        }),
      );
      final bytes = BytesBuilder(copy: false);
      for (final part in parts) {
        bytes.add(part);
      }
      await _box.delete('edit_watermark');
      await importBytes(
        bytes.takeBytes(),
        localImport: false,
        fetchedVersion: version,
      );
      await _box.put('managed_release', 'clinical-1');
      await reloadEdits();
      return;
    }
    const url = String.fromEnvironment('BANK_URL');
    final source = url.isNotEmpty
        ? Uri.parse(url)
        : kIsWeb
        ? Uri.base.resolve('/database_bundle.json')
        : Uri.parse(
            'https://anesthesiacrashcourse.web.app/database_bundle.json',
          );
    if (url.isNotEmpty && source.scheme != 'https')
      throw const FormatException('HTTPS is required');
    final requested = _latest > version ? _latest : version;
    final response = await http
        .get(
          source.replace(
            queryParameters: {
              ...source.queryParameters,
              'v': requested.toString(),
            },
          ),
        )
        .timeout(const Duration(minutes: 2));
    if (response.statusCode != 200) throw Exception('Download failed');
    await importBytes(
      response.bodyBytes,
      localImport: false,
      fetchedVersion: requested,
    );
  }
}
