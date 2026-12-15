import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models.dart';
import '../providers.dart';
import '../sfx.dart';
import '../theme.dart';
import '../widgets.dart';

/// Time Attack: 60 seconds, endless rapid-fire MC questions.
class TimeAttackScreen extends ConsumerStatefulWidget {
  const TimeAttackScreen({super.key});

  @override
  ConsumerState<TimeAttackScreen> createState() => _TimeAttackState();
}

class _TimeAttackState extends ConsumerState<TimeAttackScreen> {
  static const _duration = 60;
  List<WordEntry> _pool = [];
  Timer? _timer;
  int _left = _duration;
  int _correct = 0;

  bool _loading = true;
  bool _done = false;
  bool _flashWrong = false;

  late WordEntry _word;
  late List<String> _options;
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ds = ref.read(datasetReadyProvider).value!;
    final p = ref.read(progressProvider);
    final ids = p.srs.entries
        .where((e) => e.value.seen)
        .map((e) => e.key)
        .toList();
    _pool = await ds.entriesByIds(ids);
    if (_pool.length < 4) {
      setState(() => _loading = false);
      return;
    }
    _nextQ();
    setState(() => _loading = false);
    ref.read(sfxProvider).play(Sfx.ignite);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() {
        _left--;
        if (_left <= 0) _end();
      });
    });
  }

  void _nextQ() {
    _word = _pool[_rng.nextInt(_pool.length)];
    final opts = <String>{_word.firstMeaning};
    while (opts.length < 4) {
      opts.add(_pool[_rng.nextInt(_pool.length)].firstMeaning);
    }
    _options = opts.toList()..shuffle(_rng);
  }

  void _pick(String opt) {

    if (opt == _word.firstMeaning) {
      _correct++;
      ref.read(sfxProvider).play(Sfx.correct);
      HapticFeedback.lightImpact();
    } else {
      ref.read(sfxProvider).play(Sfx.wrong);
      HapticFeedback.heavyImpact();
      _flashWrong = true;
      Future.delayed(const Duration(milliseconds: 250),
          () => mounted ? setState(() => _flashWrong = false) : null);
    }
    setState(_nextQ);
  }

  void _end() {
    _timer?.cancel();
    _done = true;
    ref.read(progressProvider).saveTimeAttackScore(_correct);
    ref.read(progressProvider).addXp(_correct * 2);
    ref.read(sfxProvider).play(Sfx.complete);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    if (_pool.length < 4) {
      return Scaffold(
        appBar: AppBar(title: Text('Hızlı Tur')),
        body: const Center(
            child: Text('Önce birkaç kelime öğrenmelisin!')),
      );
    }
    if (_done) return _result();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            icon: Icon(Icons.close),
            onPressed: () {
              _timer?.cancel();
              Navigator.of(context).pop();
            }),
        title: Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _left / _duration,
                minHeight: 12,
                backgroundColor: AppTheme.border,
                valueColor: AlwaysStoppedAnimation(
                    _left <= 10 ? AppTheme.red : AppTheme.orange),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Icon(Icons.timer,
              color: _left <= 10 ? AppTheme.red : AppTheme.orange,
              size: 20),
          Text(' $_left',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color:
                      _left <= 10 ? AppTheme.red : AppTheme.textPrimary)),
        ]),
      ),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        color: _flashWrong
            ? AppTheme.red.withValues(alpha: 0.08)
            : Colors.transparent,
        padding: const EdgeInsets.all(24),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$_correct doğru',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      color: AppTheme.green,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 30),
              Center(
                child: Text(_word.w,
                    style: TextStyle(
                        fontSize: 36, fontWeight: FontWeight.w900)),
              ),
              Center(
                child: IconButton(
                    icon: Icon(Icons.volume_up,
                        color: AppTheme.blue),
                    onPressed: () =>
                        ref.read(ttsProvider).speakWord(_word)),
              ),
              const Spacer(),
              for (final opt in _options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppTheme.surfaceAlt,
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _pick(opt),
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(opt,
                            style: TextStyle(fontSize: 16))),
                  ),
                ),
            ]),
      ),
    );
  }

  Widget _result() {
    final best = ref.read(progressProvider).timeAttackBest;
    final isRecord = _correct >= best && _correct > 0;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(isRecord ? Icons.emoji_events : Icons.timer,
                  size: 90,
                  color: isRecord ? AppTheme.gold : AppTheme.orange),
              const SizedBox(height: 16),
              Text('Süre doldu!',
                  style: TextStyle(
                      fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Text('$_correct',
                  style: TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.green)),
              Text('doğru cevap',
                  style: TextStyle(color: AppTheme.textMuted)),
              const SizedBox(height: 8),
              if (isRecord)
                Text('🏆 Yeni rekor!',
                    style: TextStyle(
                        color: AppTheme.gold,
                        fontWeight: FontWeight.w800,
                        fontSize: 18))
              else
                Text('Rekor: $best',
                    style: TextStyle(color: AppTheme.textMuted)),
              Text('+${_correct * 2} puan',
                  style: TextStyle(
                      color: AppTheme.gold,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 28),
              DuoButton(
                expand: false,
                padding: const EdgeInsets.symmetric(horizontal: 48),
                onPressed: () => Navigator.of(context).pop(),
                child: Text('TAMAM',
                    style: TextStyle(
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
