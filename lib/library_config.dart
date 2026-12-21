import 'package:flutter/material.dart';

import 'cache_service.dart';

List<Map<String, dynamic>> bookData = [];

Future<void> loadLibraryConfig() async {
  _populateBookData(CacheService.getCachedBooks());
}

void _populateBookData(List<dynamic> docs) {
  var mutableDocs = List<Map<String, dynamic>>.from(docs);
  mutableDocs.sort(
    (a, b) => (a['id'] ?? '').toString().compareTo((b['id'] ?? '').toString()),
  );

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
