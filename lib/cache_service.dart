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
        return decoded.map((e) => e as Map<String, dynamic>).toList();
      } catch (e) {
        debugPrint('Error parsing cached questions: $e');
      }
    }
    return [];
  }

  static Future<void> saveQuestions(String volumeId, List<Map<String, dynamic>> questions) async {
    final encoded = jsonEncode(questions, toEncodable: _customEncoder);
    await _box.put(_getQuestionsKey(volumeId), encoded);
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
      final configSnap = await FirebaseFirestore.instance.collection('config').doc('db_version').get();
      final serverVersion = configSnap.data()?['version'] ?? 1;
      
      final localVersion = _box.get('db_version', defaultValue: 0);

      if (serverVersion > localVersion) {
        // Redownload books list
        final booksSnap = await FirebaseFirestore.instance.collection('library_books').get();
        final books = booksSnap.docs.map((d) => {
          'id': d.id, 
          'color': d.data()['colorHex'], 
          'folder': d.data()['folder'],
          'chapters': d.data()['chapters']
        }).toList();
        
        await saveBooks(books);
        
        // IMPORTANT: Prevent massive Firebase read quotas!
        // Instead of looping through all books and downloading every question at once,
        // we simply clear the local question cache. 
        // This forces the app to lazily load questions only when the user opens a specific book.
        final keysToDelete = _box.keys.where((k) => k.toString().startsWith('questions_')).toList();
        await _box.deleteAll(keysToDelete);

        // Update local version after successful sync
        await _box.put('db_version', serverVersion);
        debugPrint('Cache successfully synced to version $serverVersion. Old questions cleared for lazy loading.');
      }
    } catch (e) {
      debugPrint('Error syncing cache: $e');
    }
  }

  static Future<void> downloadDatabaseBundle() async {
    try {
      final response = await http.get(Uri.parse('https://anesthesiacrashcourse.web.app/database_bundle.json'));
      if (response.statusCode != 200) {
          throw Exception("Failed to download bundle: HTTP ${response.statusCode}");
      }
      
      final String jsonString = utf8.decode(response.bodyBytes);
      final Map<String, dynamic> bundle = jsonDecode(jsonString);
      
      for (final entry in bundle.entries) {
        final volumeId = entry.key;
        final List<dynamic> rawQuestions = entry.value as List<dynamic>;
        final questionsList = rawQuestions.map((e) => e as Map<String, dynamic>).toList();
        await saveQuestions(volumeId, questionsList);
      }
      debugPrint('Successfully downloaded and cached database bundle from Storage.');
      
      // Update local bundle version
      final configSnap = await FirebaseFirestore.instance.collection('config').doc('db_version').get();
      final serverVersion = configSnap.data()?['bundle_version'] ?? 0;
      await _box.put('bundle_version', serverVersion);
    } catch (e) {
      debugPrint('Error downloading database bundle: $e');
      rethrow;
    }
  }

  static Future<bool> checkForBundleUpdate() async {
    try {
      final configSnap = await FirebaseFirestore.instance.collection('config').doc('db_version').get();
      final serverVersion = configSnap.data()?['bundle_version'] ?? 0;
      final localVersion = _box.get('bundle_version', defaultValue: 0);
      return serverVersion > localVersion;
    } catch (e) {
      debugPrint('Error checking for bundle update: $e');
      return false;
    }
  }
}
