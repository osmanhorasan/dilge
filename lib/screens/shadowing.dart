import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets.dart';

/// Shadowing / speaking practice: listen to a recorded example
/// sentence, repeat it aloud, get scored on recognized words.
class ShadowingScreen extends ConsumerStatefulWidget {
  const ShadowingScreen({super.key});

  @override
  ConsumerState<ShadowingScreen> createState() => _ShadowingState();
}

class _ShadowingState extends ConsumerState<ShadowingScreen> {
  final _speech = SpeechToText();
  List<WordEntry> _words = [];
  int _index = 0;
  bool _loading = true;
  bool _listening = false;
  bool _revealed = false;
  String _heard = '';
  double? _score;
  final _scores = <double>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ds = ref.read(datasetReadyProvider).value!;
    final progress = ref.read(progressProvider);
    final seen = progress.srs.entries
        .where((e) => e.value.seen)
        .map((e) => e.key)
        .toList();
    // prefer weakest first
    final entries = await ds.entriesByIds(seen);
    _words = entries.where((w) => w.ex.isNotEmpty).take(10).toList();
    if (mounted) setState(() => _loading = false);
  }

  WordEntry get _w => _words[_index];

  Future<void> _play() async {
    await ref.read(ttsProvider).speakExample(_w, 0);
  }

  Future<void> _toggleListen() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    final ok = await _speech.initialize();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Konuşma tanıma bu cihazda desteklenmiyor')));
      }
      return;
    }
    setState(() {
      _listening = true;
      _heard = '';
      _score = null;
    });
    _speech.listen(
      listenOptions: SpeechListenOptions(
          localeId: 'en_US', listenFor: const Duration(seconds: 8)),
      onResult: (r) {
        setState(() => _heard = r.recognizedWords);
        if (r.finalResult) {
          _listening = false;
          _grade(r.recognizedWords);
        }
      },
    );
  }

  static String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r"[^a-z\s']"), '').trim();

  void _grade(String heard) {
    final target = _w.ex.first.en;
    final targetTokens =
        _norm(target).split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    final heardTokens = _norm(heard)
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toSet();
    if (targetTokens.isEmpty) return;
    final hit =
        targetTokens.where(heardTokens.contains).length;
    final score = hit / targetTokens.length;
    setState(() {
      _score = score;
      _scores.add(score);
      _revealed = true;
    });
    if (score >= 0.8) {
      ref.read(progressProvider).addXp(5);
    }
  }

  void _next() {
    if (_index + 1 >= _words.length) {
      setState(() => _index = _words.length); // done
    } else {
      setState(() {
        _index++;
        _revealed = false;
        _heard = '';
        _score = null;
      });
    }
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    if (_words.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Konuşma Pratiği')),
        body: Center(
          child: Text('Önce birkaç kelime öğrenmelisin!',
              style: TextStyle(color: AppTheme.textMuted)),
        ),
      );
    }
    if (_index >= _words.length) {
      final avg = _scores.isEmpty
          ? 0.0
          : _scores.reduce((a, b) => a + b) / _scores.length;
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.record_voice_over,
                    size: 80, color: AppTheme.green),
                const SizedBox(height: 16),
                const Text('Tur Bitti!',
                    style: TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                    '${_scores.length} cümle • ortalama %${(avg * 100).round()}',
                    style: TextStyle(color: AppTheme.textMuted)),
                const SizedBox(height: 24),
                DuoButton(
                  color: AppTheme.green,
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Bitir',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final sentence = _w.ex.first.en;
    return Scaffold(
      appBar: AppBar(
          title: Text('Konuşma Pratiği  ${_index + 1}/${_words.length}')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                IconButton.filled(
                  icon: const Icon(Icons.volume_up, size: 30),
                  onPressed: _play,
                ),
                const SizedBox(height: 12),
                if (_revealed)
                  Text(sentence,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w600))
                else
                  Text('Dinle ve tekrarla',
                      style: TextStyle(color: AppTheme.textMuted)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          if (_heard.isNotEmpty)
            Card(
              color: AppTheme.surfaceAlt,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text('🎤 "$_heard"',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted)),
              ),
            ),
          if (_score != null) ...[
            const SizedBox(height: 16),
            Text(
                _score! >= 0.8
                    ? 'Harika! %${(_score! * 100).round()}'
                    : '%${(_score! * 100).round()} — tekrar dene',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: _score! >= 0.8
                        ? AppTheme.green
                        : AppTheme.orange)),
          ],
          const Spacer(),
          Row(children: [
            Expanded(
              child: DuoButton(
                color: _listening ? AppTheme.red : AppTheme.blue,
                onPressed: _toggleListen,
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_listening ? Icons.mic : Icons.mic_none,
                          color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(_listening ? 'Dinleniyor…' : 'Konuş',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16)),
                    ]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DuoButton(
                color: AppTheme.green,
                onPressed: _next,
                child: Text(
                    _index + 1 >= _words.length ? 'Bitir' : 'Sonraki',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
