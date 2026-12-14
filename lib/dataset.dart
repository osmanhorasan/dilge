import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'models.dart';

/// A level = one chunk file (entries/{i}.json, ~100 words).
/// A world = a CEFR band (A1..C2).
class LevelInfo {
  final int index; // chunk number, 0..72
  final int cefrIndex; // dominant CEFR of the chunk
  final int start; // first word index in index.words
  final int length;

  const LevelInfo({
    required this.index,
    required this.cefrIndex,
    required this.start,
    required this.length,
  });
}

class DatasetService {
  List<WordSummary> words = [];
  List<String> cefr = [];
  List<List<String>> topics = []; // [en, tr]
  List<LevelInfo> levels = [];

  final _chunks = <int, List<WordEntry>>{};
  final _byId = <String, WordEntry>{};
  final _idToChunk = <String, int>{};

  Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/index.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    cefr = (j['cefr'] as List).cast<String>();
    topics =
        (j['topics'] as List).map((t) => (t as List).cast<String>()).toList();
    words = (j['words'] as List).map((w) => WordSummary.fromList(w)).toList();
    _buildLevels(j['chunk'] as int? ?? 100);
    for (final level in levels) {
      for (var i = level.start; i < level.start + level.length; i++) {
        _idToChunk[words[i].id] = level.index;
      }
    }
  }

  void _buildLevels(int chunkSize) {
    for (var start = 0, i = 0; start < words.length; start += chunkSize, i++) {
      final len =
          (start + chunkSize > words.length) ? words.length - start : chunkSize;
      // dominant CEFR = CEFR of middle word (index file is CEFR-sorted)
      final mid = words[start + len ~/ 2];
      levels.add(LevelInfo(
          index: i, cefrIndex: mid.cefrIndex, start: start, length: len));
    }
  }

  /// Words belonging to a level as index summaries.
  List<WordSummary> levelWords(LevelInfo level) =>
      words.sublist(level.start, level.start + level.length);

  Future<List<WordEntry>> loadChunk(int chunkIndex) async {
    if (_chunks.containsKey(chunkIndex)) return _chunks[chunkIndex]!;
    final raw = await rootBundle
        .loadString('assets/data/entries/$chunkIndex.json');
    final list = (jsonDecode(raw) as List)
        .map((e) => WordEntry.fromJson(e))
        .toList();
    _chunks[chunkIndex] = list;
    for (final e in list) {
      _byId[e.id] = e;
    }
    return list;
  }

  /// Fetches a full entry; loads its chunk if needed. O(1).
  Future<WordEntry?> entryById(String id) async {
    if (_byId.containsKey(id)) return _byId[id];
    final chunk = _idToChunk[id];
    if (chunk == null) return null;
    await loadChunk(chunk);
    return _byId[id];
  }

  /// All entries of a topic (loads involved chunks once).
  Future<List<WordEntry>> wordsByTopic(int topicIndex) async {
    final ids = words
        .where((w) => w.topicIndex == topicIndex)
        .map((w) => w.id)
        .toList();
    final chunksNeeded =
        ids.map((id) => _idToChunk[id]).whereType<int>().toSet();
    for (final c in chunksNeeded) {
      await loadChunk(c);
    }
    return ids.map((id) => _byId[id]).whereType<WordEntry>().toList();
  }

  /// Entries for arbitrary word ids (favorites, due lists...).
  Future<List<WordEntry>> entriesByIds(Iterable<String> ids) async {
    final list = ids.toList();
    final chunks =
        list.map((id) => _idToChunk[id]).whereType<int>().toSet();
    for (final c in chunks) {
      await loadChunk(c);
    }
    return list.map((id) => _byId[id]).whereType<WordEntry>().toList();
  }

  int cefrIndexOf(String code) => cefr.indexOf(code);
  String topicTr(int i) => (i >= 0 && i < topics.length) ? topics[i][1] : '';
  String topicEn(int i) => (i >= 0 && i < topics.length) ? topics[i][0] : '';
}
