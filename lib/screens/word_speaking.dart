import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets.dart';

/// Word-level speaking drill: hear the word, say it aloud, get
/// verified by on-device speech recognition. XP for good attempts.
class WordSpeakingScreen extends ConsumerStatefulWidget {
  const WordSpeakingScreen({super.key});

  @override
  ConsumerState<WordSpeakingScreen> createState() =>
      _WordSpeakingState();
}

class _WordSpeakingState extends ConsumerState<WordSpeakingScreen> {
  final _speech = SpeechToText();
  List<WordEntry> _words = [];
  int _index = 0;
  bool _loading = true;
  bool _listening = false;
  String _heard = '';
  bool? _ok;
  final _score = <bool>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ds = ref.read(datasetReadyProvider).value!;
    final progress = ref.read(progressProvider);
    // weakest seen words first, then a few randoms
    final entries = progress.srs.entries
        .where((e) => e.value.seen)
        .toList()
      ..sort((a, b) => a.value.stage.compareTo(b.value.stage));
    final ids = entries.map((e) => e.key).take(12).toList();
    _words = await ds.entriesByIds(ids);
    if (mounted) setState(() => _loading = false);
  }

  WordEntry get _w => _words[_index];

  static String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

  int _lev(String a, String b) {
    var prev = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        cur[j] = [
          prev[j] + 1,
          cur[j - 1] + 1,
          prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ].reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  bool _match(String heard, String target) {
    final h = _norm(heard);
    final t = _norm(target);
    if (h.isEmpty || t.isEmpty) return false;
    if (h == t || h.contains(t) || t.contains(h)) return true;
    // tolerate one misheard letter on longer words
    return t.length >= 5 && _lev(h, t) <= 1;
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
      _ok = null;
    });
    _speech.listen(
      listenOptions: SpeechListenOptions(
          localeId: 'en_US', listenFor: const Duration(seconds: 5)),
      onResult: (r) {
        setState(() => _heard = r.recognizedWords);
        if (r.finalResult) {
          _listening = false;
          _grade(r.recognizedWords);
        }
      },
    );
  }

  void _grade(String heard) {
    final ok = _match(heard, _w.w);
    setState(() {
      _ok = ok;
      _score.add(ok);
    });
    if (ok) ref.read(progressProvider).addXp(3);
  }

  void _next() {
    if (_index + 1 >= _words.length) {
      setState(() => _index = _words.length);
    } else {
      setState(() {
        _index++;
        _heard = '';
        _ok = null;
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
        appBar: AppBar(title: const Text('Sesli Telaffuz')),
        body: Center(
          child: Text('Önce birkaç kelime öğrenmelisin!',
              style: TextStyle(color: AppTheme.textMuted)),
        ),
      );
    }
    if (_index >= _words.length) {
      final okCount = _score.where((s) => s).length;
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
                    '${_score.length} kelime • $okCount doğru',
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

    return Scaffold(
      appBar: AppBar(
          title: Text('Sesli Telaffuz  ${_index + 1}/${_words.length}')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(_w.imagePath,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.image, size: 60)),
                ),
                const SizedBox(height: 16),
                IconButton.filled(
                  icon: const Icon(Icons.volume_up, size: 30),
                  onPressed: () =>
                      ref.read(ttsProvider).speakWord(_w),
                ),
                const SizedBox(height: 8),
                Text('Dinle ve aynısını söyle',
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
          if (_ok != null) ...[
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(_ok! ? Icons.check_circle : Icons.cancel,
                  color:
                      _ok! ? AppTheme.green : AppTheme.red, size: 28),
              const SizedBox(width: 8),
              Text(
                  _ok!
                      ? 'Harika telaffuz! +3 puan'
                      : '"${_w.w}" — tekrar dene',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _ok! ? AppTheme.green : AppTheme.orange)),
            ]),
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
