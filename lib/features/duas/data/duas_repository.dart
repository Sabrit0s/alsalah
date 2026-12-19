import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../adhkar/data/adhkar_repository.dart';

class DuaChapter {
  const DuaChapter({required this.id, required this.title, required this.items});
  final int id;
  final String title;
  final List<Dhikr> items;
}

class DuaCategory {
  const DuaCategory({required this.id, required this.title, required this.chapters});
  final int id;
  final String title;
  final List<DuaChapter> chapters;
}

/// الأدعية من "حصن المسلم" وأسماء الله الحسنى (content/adhkar/duas.json وnames.json).
class DuasRepository {
  DuasRepository._();

  static List<DuaCategory>? _duas;
  static List<String>? _names;

  static List<DuaCategory> parseDuas(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return [
      for (final c in (j['categories'] as List).cast<Map<String, dynamic>>())
        DuaCategory(
          id: (c['id'] as num).toInt(),
          title: c['title'] as String,
          chapters: [
            for (final ch in (c['chapters'] as List).cast<Map<String, dynamic>>())
              DuaChapter(
                id: (ch['id'] as num).toInt(),
                title: ch['title'] as String,
                items: [
                  for (final i in (ch['items'] as List).cast<Map<String, dynamic>>())
                    Dhikr.fromJson(i),
                ],
              ),
          ],
        ),
    ];
  }

  static List<String> parseNames(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return [
      for (final n in (j['names'] as List).cast<Map<String, dynamic>>())
        n['name'] as String,
    ];
  }

  static Future<List<DuaCategory>> duas() async =>
      _duas ??= parseDuas(await rootBundle.loadString('content/adhkar/duas.json'));

  static Future<List<String>> names() async =>
      _names ??= parseNames(await rootBundle.loadString('content/adhkar/names.json'));
}
