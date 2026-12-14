import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../dataset.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import 'dictionary.dart';

/// Knowledge Map: all 7,298 words as a mastery grid, per CEFR world.
/// Dot color = mastery stage (grey unseen -> green -> blue -> gold).
class MapScreen extends ConsumerWidget {
  const MapScreen({super.key});

  static const _stageColors = [
    Color(0xFF2A3A48), // unseen
    AppTheme.green, // tohum
    AppTheme.blue, // filiz
    AppTheme.gold, // ustalaşmış
  ];
  static const _worldColors = [
    AppTheme.green, AppTheme.blue, AppTheme.purple,
    AppTheme.orange, AppTheme.red, AppTheme.violet,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ds = ref.watch(datasetReadyProvider).value!;
    final p = ref.watch(progressProvider);
    final totalAttempts = p.srs.values
        .fold<int>(0, (s, r) => s + r.correct + r.wrong);
    final accuracy = totalAttempts == 0
        ? 0
        : (p.srs.values.fold<int>(0, (s, r) => s + r.correct) /
                totalAttempts *
                100)
            .round();

    return Scaffold(
      appBar: AppBar(title: Text('Bilgi Haritası')),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              _stat('Öğrenilen', '${p.learnedCount}', AppTheme.green),
              _stat('Ustalaşan', '${p.masteredCount}', AppTheme.gold),
              _stat('Doğruluk', '%$accuracy', AppTheme.blue),
              _stat('Favori', '${p.favorites.length}', AppTheme.red),
            ]),
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              _Legend(color: Color(0xFF2A3A48), label: 'Yeni'),
              _Legend(color: AppTheme.green, label: 'Tohum'),
              _Legend(color: AppTheme.blue, label: 'Filiz'),
              _Legend(color: AppTheme.gold, label: 'Ustalaşmış'),
            ]),
          ),
        ),
        for (var w = 0; w < ds.cefr.length; w++) ...[
          SliverToBoxAdapter(child: _worldHeader(ds, w, p)),
          _worldGrid(ds, w, p),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 60)),
      ]),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: color)),
              Text(label,
                  style: TextStyle(
                      fontSize: 11, color: AppTheme.textMuted)),
            ]),
          ),
        ),
      );

  Widget _worldHeader(DatasetService ds, int w, dynamic p) {
    final words = ds.words.where((e) => e.cefrIndex == w).toList();
    final mastered =
        words.where((e) => (p.srs[e.id]?.stage ?? 0) == 3).length;
    final color = _worldColors[w % _worldColors.length];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(8)),
          child: Text(ds.cefr[w],
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 10),
        Text('$mastered/${words.length} ustalaşmış',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
      ]),
    );
  }

  Widget _worldGrid(DatasetService ds, int w, dynamic p) {
    final words = ds.words.where((e) => e.cefrIndex == w).toList();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 30, mainAxisSpacing: 4, crossAxisSpacing: 4),
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final word = words[i];
            final stage = p.srs[word.id]?.stage ?? 0;
            return GestureDetector(
              onTap: () => _showWord(context, word.id),
              child: Container(
                decoration: BoxDecoration(
                  color: _stageColors[stage],
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            );
          },
          childCount: words.length,
        ),
      ),
    );
  }

  static void _showWord(BuildContext context, String id) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _WordPeek(wordId: id),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: AppTheme.textMuted)),
        ]),
      );
}

class _WordPeek extends ConsumerWidget {
  final String wordId;
  const _WordPeek({required this.wordId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ds = ref.watch(datasetReadyProvider).value!;
    return FutureBuilder<WordEntry?>(
      future: ds.entryById(wordId),
      builder: (context, snap) {
        final w = snap.data;
        if (w == null) {
          return const SizedBox(
              height: 120, child: Center(child: CircularProgressIndicator()));
        }
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(w.imagePath,
                    width: 70,
                    height: 70,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Icon(Icons.image)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.w,
                          style: TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800)),
                      Text(w.allMeanings,
                          maxLines: 2,
                          style: TextStyle(
                              color: AppTheme.textMuted)),
                    ]),
              ),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: Icon(Icons.menu_book, size: 18),
                label: Text('Detay'),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => WordDetailScreen(entry: w)));
                },
              ),
            ),
          ]),
        );
      },
    );
  }
}
