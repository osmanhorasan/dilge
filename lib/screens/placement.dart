import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets.dart';

/// Placement quiz: shows ~18 words spread over CEFR bands.
/// "Biliyorum" marks the word as known (seeded into SRS) and
/// completes all levels below your estimated band.
class PlacementScreen extends ConsumerStatefulWidget {
  const PlacementScreen({super.key});

  @override
  ConsumerState<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends ConsumerState<PlacementScreen> {
  List<WordSummary> _sample = [];
  int _i = 0;
  bool _reveal = false;
  final _known = <String>[];
  final _bandHits = <int, List<int>>{}; // cefr -> [known, total]
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _build();
  }

  void _build() {
    final ds = ref.read(datasetReadyProvider).value!;
    final rng = Random();
    final sample = <WordSummary>[];
    for (var band = 0; band < ds.cefr.length; band++) {
      final pool =
          ds.words.where((w) => w.cefrIndex == band).toList()..shuffle(rng);
      sample.addAll(pool.take(3));
      _bandHits[band] = [0, 3];
    }
    sample.shuffle(rng);
    _sample = sample;
  }

  void _answer(bool knows) {
    final w = _sample[_i];
    if (knows) {
      _known.add(w.id);
      _bandHits[w.cefrIndex]![0]++;
    }
    if (_i + 1 >= _sample.length) {
      _apply();
      setState(() => _done = true);
    } else {
      setState(() {
        _i++;
        _reveal = false;
      });
    }
  }

  int _recommendedBand() {
    // highest band where user knew at least half the sample
    var best = -1;
    for (var b = 0; b < 6; b++) {
      if ((_bandHits[b]?[0] ?? 0) * 2 >= (_bandHits[b]?[1] ?? 1)) best = b;
    }
    return best;
  }

  void _apply() {
    final ds = ref.read(datasetReadyProvider).value!;
    final progress = ref.read(progressProvider);
    final band = _recommendedBand();
    // complete all levels strictly below the recommended band's first level
    var through = -1;
    if (band >= 0) {
      final firstOfBand =
          ds.levels.indexWhere((l) => l.cefrIndex == band);
      if (firstOfBand > 0) through = firstOfBand - 1;
    }
    progress.applyPlacement(through, _known);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _result();
    final w = _sample[_i];
    return Scaffold(
      appBar: AppBar(
        title: Text('Seviye Testi'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(8),
          child: LinearProgressIndicator(
            value: _i / _sample.length,
            minHeight: 8,
            backgroundColor: AppTheme.surfaceAlt,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text('${_i + 1} / ${_sample.length}',
                style: TextStyle(color: AppTheme.textMuted)),
            const Spacer(),
            GestureDetector(
              onTap: () => setState(() => _reveal = true),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border, width: 2),
                ),
                child: Column(children: [
                  Text(w.word,
                      style: TextStyle(
                          fontSize: 34, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(w.ipa,
                      style: TextStyle(color: AppTheme.textMuted)),
                  const SizedBox(height: 16),
                  if (_reveal)
                    Text(w.zh,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20))
                  else
                    Text('Anlamını görmek için dokun',
                        style: TextStyle(color: AppTheme.textMuted)),
                ]),
              ),
            ),
            const Spacer(),
            Row(children: [
              Expanded(
                child: DuoButton(
                  color: AppTheme.red,
                  onPressed: () => _answer(false),
                  child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.close, color: Colors.white),
                        SizedBox(width: 4),
                        Text('Bilmiyorum',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800)),
                      ]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DuoButton(
                  color: AppTheme.green,
                  onPressed: () => _answer(true),
                  child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check, color: Colors.white),
                        SizedBox(width: 4),
                        Text('Biliyorum',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800)),
                      ]),
                ),
              ),
            ]),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Widget _result() {
    final band = _recommendedBand();
    final ds = ref.read(datasetReadyProvider).value!;
    final label = band < 0 ? 'A1 (başlangıç)' : ds.cefr[band];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.emoji_events,
                  size: 80, color: AppTheme.gold),
              const SizedBox(height: 16),
              Text('Test bitti!',
                  style:
                      TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text('${_known.length}/${_sample.length} kelime biliyorsun',
                  style: TextStyle(fontSize: 18)),
              const SizedBox(height: 8),
              Text('Önerilen başlangıç: $label',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.blue)),
              const SizedBox(height: 8),
              Text(
                band > 0
                    ? 'Önceki seviyeler tamamlanmış sayıldı, bildiklerin tekrara çıkmayacak.'
                    : 'Sıfırdan başlıyoruz — en iyi yer burası!',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textMuted),
              ),
              const SizedBox(height: 28),
              DuoButton(
                expand: false,
                padding: const EdgeInsets.symmetric(horizontal: 56),
                onPressed: () => Navigator.of(context).pop(),
                child: Text('BAŞLA',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: Colors.white)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
