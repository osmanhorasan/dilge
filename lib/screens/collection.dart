import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import 'dictionary.dart';

/// Collection album: learned words become cards. Stage 2/3 words
/// render in color, stage 1 dimmed — a Panini-style album.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionState();
}

class _CollectionState extends ConsumerState<CollectionScreen> {
  List<(WordEntry, int)> _cards = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ds = ref.read(datasetReadyProvider).value!;
    final p = ref.read(progressProvider);
    final byStage = p.srs.entries
        .where((e) => e.value.seen)
        .toList()
      ..sort((a, b) => b.value.stage.compareTo(a.value.stage));
    final entries =
        await ds.entriesByIds(byStage.map((e) => e.key));
    final stageOf = {for (final e in byStage) e.key: e.value.stage};
    _cards = entries.map((e) => (e, stageOf[e.id] ?? 1)).toList();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final mastered = _cards.where((c) => c.$2 == 3).length;
    final growing = _cards.where((c) => c.$2 == 2).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Koleksiyon')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _cards.isEmpty
              ? Center(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/brand/empty.webp',
                            width: 160,
                            errorBuilder: (_, _, _) => const Icon(
                                Icons.collections_bookmark,
                                size: 80)),
                        const SizedBox(height: 12),
                        Text('Kart koleksiyonun boş',
                            style:
                                TextStyle(color: AppTheme.textMuted)),
                      ]))
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceAround,
                        children: [
                          _stat('Ustalaşmış', '$mastered',
                              AppTheme.gold),
                          _stat('Büyüyen', '$growing', AppTheme.blue),
                          _stat('Toplam', '${_cards.length}',
                              AppTheme.green),
                        ]),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.72),
                      itemCount: _cards.length,
                      itemBuilder: (_, i) =>
                          _card(_cards[i].$2, _cards[i].$1),
                    ),
                  ),
                ]),
    );
  }

  Widget _stat(String label, String value, Color color) =>
      Column(children: [
        Text(value,
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color)),
        Text(label,
            style:
                TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      ]);

  Widget _card(int stage, WordEntry entry) {
    final borderColor = switch (stage) {
      3 => AppTheme.gold,
      2 => AppTheme.blue,
      _ => AppTheme.border,
    };
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => WordDetailScreen(entry: entry))),
      child: Opacity(
        opacity: stage >= 2 ? 1 : 0.55,
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: borderColor, width: stage == 3 ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Expanded(
              child: Image.asset(entry.imagePath,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  cacheWidth: 200,
                  errorBuilder: (_, _, _) => const Center(
                      child: Icon(Icons.image, size: 36))),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(entry.w,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
  }
}
