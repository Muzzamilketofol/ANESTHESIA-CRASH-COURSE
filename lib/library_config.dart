import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'cache_service.dart';

List<Map<String, dynamic>> bookData = [];

Future<void> loadLibraryConfig() async {
  try {
    // 1. Try to load from local Hive cache first
    final cachedBooks = CacheService.getCachedBooks();
    if (cachedBooks.isNotEmpty) {
      _populateBookData(cachedBooks);
      return;
    }

    // 2. If no cache, wait for Firebase
    final snap = await FirebaseFirestore.instance.collection('library_books').get(const GetOptions(source: Source.serverAndCache));
    final books = snap.docs.map((d) => {
      'id': d.id, 
      'color': d.data()['colorHex'], 
      'folder': d.data()['folder'],
      'chapters': d.data()['chapters'],
      'isHidden': d.data().containsKey('isHidden') ? d.data()['isHidden'] : false,
    }).toList();
    _populateBookData(books);
    
    // Save to cache for next time
    await CacheService.saveBooks(books);
  } catch (e) {
    debugPrint('Error loading library config: $e');
  }
}

void _populateBookData(List<dynamic> docs) {
  var mutableDocs = List<Map<String, dynamic>>.from(docs);
  mutableDocs.sort((a, b) => (a['id'] ?? '').toString().compareTo((b['id'] ?? '').toString()));
  
  bookData = mutableDocs.map((data) {
    List<String> chapters = [];
    if (data['chapters'] != null) {
      chapters = (data['chapters'] as List).map((c) => c.toString()).toList();
    }
    
    return {
      'folder': data['folder'] ?? data['id'],
      'bookTitle': data['id'],
      'colorHex': data['color'] ?? '#007AFF',
      'color': _hexToColor(data['color'] ?? '#007AFF'),
      'chapters': chapters,
      'isHidden': data['isHidden'] ?? false,
    };
  }).toList();
}

Color _hexToColor(String code) {
  code = code.replaceAll('#', '');
  if (code.length == 6) {
    code = 'FF$code';
  }
  try {
    return Color(int.parse(code, radix: 16));
  } catch (e) {
    return Colors.blue;
  }
}
