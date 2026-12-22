import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import 'dictionary.dart';

/// Mini reading: example sentences from learned words grouped into a
/// short passage. Tap a sentence to reveal its Turkish translation,
/// tap the speaker to hear the studio recording.
class ReadingScreen extends ConsumerStatefulWidget {
  const ReadingScreen({super.key});

  @override
  ConsumerState<ReadingScreen> createState() => _ReadingState();
}

class _ReadingState extends ConsumerState<ReadingScreen> {
  List<WordEntry> _words = [];
  bool _loading = true;
  final Set<int> _revealed = {};
  Map<String, WordSummary> _wordMap = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ds = ref.read(datasetReadyProvider).value!;
    final progress = ref.read(progressProvider);
    // frontier-level words with example sentences
    final frontier =
        progress.completedLevels.clamp(0, ds.levels.length - 1);
    final summaries = ds.levelWords(ds.levels[frontier]);
    final entries =
        await ds.entriesByIds(summaries.map((s) => s.id).take(30));
    _words = entries.where((w) => w.ex.isNotEmpty).take(6).toList();
    _wordMap = {for (final w in ds.words) w.word.toLowerCase(): w};
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final tts = ref.read(ttsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mini Okuma')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _words.isEmpty
              ? Center(
                  child: Text('Henüz okunacak cümle yok',
                      style: TextStyle(color: AppTheme.textMuted)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                        'Cümlelere dokunarak Türkçesini gör; '
                        'kelimeye dokunup detayına gidebilirsin.',
                        style: TextStyle(
                            color: AppTheme.textMuted, fontSize: 13)),
                    const SizedBox(height: 12),
                    for (var i = 0; i < _words.length; i++)
                      _sentenceCard(i, _words[i], tts),
                    const SizedBox(height: 8),
                    Card(
                      color: AppTheme.surfaceAlt,
                      child: ListTile(
                        leading: const Icon(Icons.menu_book,
                            color: AppTheme.purple),
                        title: const Text('Kelime detayları'),
                        subtitle: Text(
                            '${_words.length} kelime — dokun ve incele'),
                      ),
                    ),
                    for (final w in _words)
                      Card(
                        child: ListTile(
                          title: Text(w.w,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700)),
                          subtitle: Text(w.firstMeaning,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          trailing: IconButton(
                            icon: const Icon(Icons.volume_up,
                                color: AppTheme.blue),
                            onPressed: () => tts.speakWord(w),
                          ),
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      WordDetailScreen(entry: w))),
                        ),
                      ),
                  ]),
    );
  }

  /// Sentence with each known word tappable → word detail.
  Widget _sentenceText(String en) {
    final parts = en.split(' ');
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final p in parts)
          Builder(builder: (_) {
            final clean = p
                .replaceAll(RegExp(r"[^\w'’-]"), '')
                .toLowerCase();
            final hit = _wordMap[clean];
            final text = Text('$p ',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: hit != null
                        ? AppTheme.blue
                        : AppTheme.textPrimary));
            if (hit == null) return text;
            return GestureDetector(
              onTap: () => _openWord(hit),
              child: text,
            );
          }),
      ],
    );
  }

  Future<void> _openWord(WordSummary s) async {
    final ds = ref.read(datasetReadyProvider).value!;
    final e = await ds.entryById(s.id);
    if (e == null || !mounted) return;
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => WordDetailScreen(entry: e)));
  }

  Widget _sentenceCard(int i, WordEntry w, dynamic tts) {
    final ex = w.ex.first;
    final revealed = _revealed.contains(i);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() {
          revealed ? _revealed.remove(i) : _revealed.add(i);
        }),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sentenceText(ex.en),
                    if (revealed) ...[
                      const SizedBox(height: 6),
                      Text(ex.zh,
                          style: TextStyle(color: AppTheme.textMuted)),
                    ],
                  ]),
            ),
            IconButton(
              icon: const Icon(Icons.volume_up, color: AppTheme.blue),
              onPressed: () => tts.speakExample(w, 0),
            ),
          ]),
        ),
      ),
    );
  }
}
