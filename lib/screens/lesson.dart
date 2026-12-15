import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models.dart';
import '../providers.dart';
import '../quiz.dart';
import '../sfx.dart';
import '../theme.dart';
import '../widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

class LessonScreen extends ConsumerStatefulWidget {
  final int levelIndex;
  /// When set, quizzes these words instead of a level chunk (review mode).
  final List<WordEntry>? reviewWords;
  final String? title;
  /// Legendary: no flashcards, hard questions only, 3 hearts.
  final bool legendary;
  /// Listening mode: only listening + dictation questions.
  final bool audioOnly;
  /// Daily challenge: deterministic seed + score saved once per day.
  final int? seed;
  final bool challenge;

  const LessonScreen({super.key, required this.levelIndex, this.reviewWords, this.title, this.legendary = false, this.audioOnly = false, this.seed, this.challenge = false});

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

enum _PairState { idle, selected, matched, wrong }

class _LessonScreenState extends ConsumerState<LessonScreen> {
  late final QuizEngine _engine;
  final _typed = TextEditingController();

  List<QuizQuestion> _questions = [];
  int _qi = 0;
  int _hearts = 5;
  int _xpGained = 0;
  int _answeredCount = 0;
  int _correctCount = 0;
  String? _selected;
  bool? _lastOk; // null = not yet answered this question
  bool _failed = false;
  bool _finished = false;
  bool _loading = true;
  final Map<String, bool> _wordResults = {};

  // matchPairs state
  WordEntry? _pairSelWord;
  String? _pairSelMeaning;
  String? _pairFlash; // 'wordId|meaning' of the last failed attempt
  final Set<String> _pairMatched = {};
  int _pairMistakes = 0;

  // scramble state
  List<String> _tiles = [];
  final List<int> _picked = [];

  // combo + celebration
  int _combo = 0;
  int _maxCombo = 0;
  late ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    _engine = QuizEngine(seed: widget.seed);
    if (widget.legendary) _hearts = 3;
    _load();
  }

  @override
  void dispose() {
    _confetti.dispose();
    _typed.dispose();
    super.dispose();
  }

  List<WordEntry> _pool = [];

  Future<void> _load() async {
    final ds = ref.read(datasetReadyProvider).value!;
    _pool = widget.reviewWords ??
        await ds.loadChunk(ds.levels[widget.levelIndex].index);
    _questions = _engine.build(_pool,
        srs: ref.read(progressProvider).srs,
        hardOnly: widget.legendary,
        audioOnly: widget.audioOnly);
    setState(() => _loading = false);
    _maybeSpeak();
  }

  QuizQuestion get _q => _questions[_qi];
  bool get _isMc => _q.type == QuestionType.enToTr ||
      _q.type == QuestionType.trToEn ||
      _q.type == QuestionType.listening ||
      _q.type == QuestionType.synonym ||
      _q.type == QuestionType.cloze ||
      _q.type == QuestionType.collocation;

  void _maybeSpeak() {
    if (_loading) return;
    if (_q.type == QuestionType.listening) {
      ref.read(ttsProvider).speakWord(_q.word);
    } else if (_q.type == QuestionType.dictation) {
      ref.read(ttsProvider).speakExample(_q.word, _q.exampleIndex);
    }
  }

  void _next() {
    setState(() {
      _selected = null;
      _lastOk = null;
      _typed.clear();
      _pairSelWord = null;
      _pairSelMeaning = null;
      _pairFlash = null;
      _pairMatched.clear();
      _pairMistakes = 0;
      _tiles = [];
      _picked.clear();
      _qi++;
      if (_qi >= _questions.length) _finish();
    });
    ref.read(sfxProvider).play(Sfx.page);
    _maybeSpeak();
  }

  void _grade(String answer) {
    if (_lastOk != null) return;
    final ok = (_q.type == QuestionType.typing ||
            _q.type == QuestionType.scramble)
        ? _engine.checkTyped(answer, _q.correct)
        : _q.type == QuestionType.dictation
            ? _engine.checkSentence(answer, _q.correct)
            : _q.type == QuestionType.sentenceScramble
                ? _engine.checkOrder(answer, _q.correct)
                : answer == _q.correct;

    setState(() {
      _lastOk = ok;
      _answeredCount++;
      if (ok) {
        _combo++;
        if (_combo > _maxCombo) _maxCombo = _combo;
        _correctCount++;
        final gain = 10 + (_combo * 2).clamp(0, 10);
        _xpGained += gain;
        HapticFeedback.lightImpact();
        ref.read(sfxProvider).play(
            _combo >= 5 ? Sfx.ignite : Sfx.correct);
        ref.read(ttsProvider).speakWord(_q.word);
      } else {
        _combo = 0;
        _hearts--;
        HapticFeedback.heavyImpact();
        ref.read(sfxProvider).play(Sfx.wrong);
        if (_hearts <= 0) _failed = true;
      }
      _wordResults[_q.word.id] = ok;
    });

    final progress = ref.read(progressProvider);
    progress.gradeWord(_q.word.id, ok);
    if (ok) progress.addXp(10 + (_combo * 2).clamp(0, 10));
  }

  void _finish() {
    _finished = true;
    final accuracy = _answeredCount == 0 ? 0.0 : _correctCount / _answeredCount;
    final stars = accuracy >= 0.9 ? 3 : accuracy >= 0.7 ? 2 : 1;
    final bonus = 20 + stars * 5;
    _xpGained += bonus;

    final progress = ref.read(progressProvider);
    final boosted = progress.applyBoost(bonus);
    _xpGained += boosted - bonus;
    progress.addXp(boosted);
    final perfect = _correctCount == _answeredCount && _answeredCount > 0;
    progress.completeLevel(
        widget.reviewWords == null ? widget.levelIndex : -1, stars, _xpGained,
        perfect: perfect);
    if (widget.reviewWords != null) {
      progress.markReviewDone(_answeredCount);
    }
    _stars = stars;
    _confetti.play();
    if (perfect) {
      ref.read(ttsProvider).speak('Perfect! Amazing job!');
    } else {
      ref.read(sfxProvider).play(Sfx.complete);
    }
    if (widget.challenge) {
      progress.saveChallengeScore(_correctCount * 10);
    }
  }

  int _stars = 0;

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_failed) return _failScreen();
    if (_finished) return _resultScreen();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            icon: Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop()),
        title: Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _qi / _questions.length,
                minHeight: 12,
                backgroundColor: AppTheme.border,
                valueColor:
                    const AlwaysStoppedAnimation(Color(0xFF58CC02)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (widget.legendary)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.workspace_premium, color: AppTheme.gold),
            ),
          if (_combo >= 3)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(children: [
                Icon(Icons.local_fire_department,
                    color: AppTheme.orange, size: 18),
                Text('x$_combo',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.orange)),
              ]),
            ).animate().scaleXY(begin: 1.3, end: 1.0),
          Icon(Icons.favorite, color: Colors.red),
          Text(' $_hearts',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                          begin: const Offset(0.06, 0), end: Offset.zero)
                      .animate(CurvedAnimation(
                          parent: anim, curve: Curves.easeOut)),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                  key: ValueKey(_qi), child: _buildQuestion()),
            ),
          ),
          _buildFooter(),
        ]),
      ),
    );
  }

  Widget _buildQuestion() {
    switch (_q.type) {
      case QuestionType.flashcard:
        return _flashcard();
      case QuestionType.enToTr:
        return _mc('Doğru çeviriyi seç', showImage: true, showWord: true);
      case QuestionType.trToEn:
        return _mc('"${_q.word.firstMeaning}" hangisi?', showImage: false);
      case QuestionType.listening:
        return _mc('Duyduğun kelimeyi seç', listening: true);
      case QuestionType.typing:
        return _typing();
      case QuestionType.matchPairs:
        return _matchPairs();
      case QuestionType.scramble:
        return _scramble();
      case QuestionType.synonym:
        return _mc(
            '"${_q.word.w}" kelimesinin ${_q.isSynonym ? "eş" : "zıt"} anlamlısı hangisi?',
            showImage: false,
            showWord: true);
      case QuestionType.cloze:
        return _mc('Boşluğu doldur', sentence: _q.sentence);
      case QuestionType.collocation:
        return _mc('Kalıbı tamamla', sentence: _q.sentence);
      case QuestionType.dictation:
        return _dictation();
      case QuestionType.sentenceScramble:
        return _sentenceScramble();
    }
  }

  Widget _flashcard() {
    final w = _q.word;
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        // swipe right/left -> next card (biliyorum / tekrar bak)
        if ((d.primaryVelocity ?? 0).abs() > 200) _next();
      },
      child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(w.imagePath,
              height: 200,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.image, size: 120)),
        ),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(w.w,
              style:
                  TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
          IconButton(
              icon: Icon(Icons.volume_up, color: Color(0xFF1CB0F6)),
              onPressed: () => ref.read(ttsProvider).speakWord(w)),
        ]),
        Text(w.uk, style: TextStyle(color: AppTheme.textMuted)),
        const SizedBox(height: 8),
        Text(w.allMeanings,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18)),
        if (w.ex.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: Text(w.ex.first.en),
              subtitle: Text(w.ex.first.zh),
              trailing: IconButton(
                  icon: Icon(Icons.volume_up),
                  onPressed: () =>
                      ref.read(ttsProvider).speakExample(w, 0)),
            ),
          ),
        ],
        if (w.tip.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lightbulb_outline,
                size: 18, color: AppTheme.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(w.tip,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textMuted)),
            ),
          ]),
        ],
        const SizedBox(height: 20),
        Text('Devam için kaydır veya butona bas',
            style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
      ]),
      ),
    );
  }

  Widget _mc(String prompt,
      {bool showImage = false,
      bool showWord = false,
      bool listening = false,
      String? sentence}) {
    final w = _q.word;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(prompt,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        if (sentence != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Text(sentence,
                style: TextStyle(fontSize: 18, height: 1.4)),
          ),
        if (showImage)
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(w.imagePath,
                  height: 140,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.image, size: 80)),
            ),
          ),
        if (showWord)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(w.w,
                    style: TextStyle(
                        fontSize: 28, fontWeight: FontWeight.bold)),
                IconButton(
                    icon: Icon(Icons.volume_up,
                        color: Color(0xFF1CB0F6)),
                    onPressed: () => ref.read(ttsProvider).speakWord(w)),
              ]),
            ),
          ),
        if (listening)
          Center(
            child: IconButton.filled(
              iconSize: 48,
              icon: Icon(Icons.volume_up),
              onPressed: () => ref.read(ttsProvider).speakWord(w),
            ),
          ),
        const Spacer(),
        for (final opt in _q.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _optionButton(opt),
          ),
      ]),
    );
  }

  Widget _optionButton(String opt) {
    final answered = _lastOk != null;
    final isSel = _selected == opt;
    final isCorrect = opt == _q.correct;
    Color? border;
    Color? bg;
    if (answered && isCorrect) {
      border = AppTheme.green;
      bg = AppTheme.green.withValues(alpha: 0.15);
    } else if (answered && isSel && !isCorrect) {
      border = Colors.red;
      bg = AppTheme.red.withValues(alpha: 0.15);
    } else if (isSel) {
      border = AppTheme.blue;
      bg = AppTheme.blue.withValues(alpha: 0.15);
    }
    return OutlinedButton(
      onPressed: answered
          ? null
          : () {
              ref.read(sfxProvider).play(Sfx.tap);
              setState(() => _selected = opt);
            },
      onLongPress: answered ? null : () => _peekOption(opt),
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        side: BorderSide(color: border ?? AppTheme.border, width: 2),
        padding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Align(
          alignment: Alignment.centerLeft,
          child: Text(opt, style: TextStyle(fontSize: 16))),
    );
  }

  /// Long-press an option -> mini word preview (image + meaning + audio).
  void _peekOption(String opt) {
    // match option to a pool entry by word or by meaning text
    WordEntry? hit;
    for (final e in _pool) {
      if (e.w == opt || e.firstMeaning == opt) {
        hit = e;
        break;
      }
    }
    ref.read(sfxProvider).play(Sfx.flip);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: hit == null
              ? Row(children: [
                  Expanded(
                      child: Text(opt,
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800))),
                  IconButton.filled(
                      icon: Icon(Icons.volume_up),
                      onPressed: () =>
                          ref.read(ttsProvider).speak(opt)),
                ])
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(hit.imagePath,
                        height: 140,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Icon(Icons.image, size: 80)),
                  ),
                  const SizedBox(height: 10),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(hit.w,
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    IconButton(
                        icon: Icon(Icons.volume_up,
                            color: AppTheme.blue),
                        onPressed: () =>
                            ref.read(ttsProvider).speakWord(hit!)),
                  ]),
                  Text(hit.allMeanings,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted)),
                  const SizedBox(height: 8),
                ]),
        ),
      ),
    );
  }

  Widget _dictation() {
    final w = _q.word;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Duyduğunu yaz',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        Center(
          child: IconButton.filled(
            iconSize: 48,
            icon: Icon(Icons.volume_up),
            onPressed: () =>
                ref.read(ttsProvider).speakExample(w, _q.exampleIndex),
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _typed,
          autofocus: true,
          enabled: _lastOk == null,
          autocorrect: false,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'cümleyi yaz...',
            filled: true,
            fillColor: _lastOk == true
                ? AppTheme.green.withValues(alpha: 0.15)
                : _lastOk == false
                    ? AppTheme.red.withValues(alpha: 0.15)
                    : AppTheme.surfaceAlt,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onSubmitted: _lastOk == null ? _grade : null,
        ),
      ]),
    );
  }

  Widget _typing() {
    final w = _q.word;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('İngilizcesini yaz',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(w.firstMeaning,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
        if (w.ex.isNotEmpty)
          TextButton.icon(
            onPressed: () => ref.read(ttsProvider).speakWord(w),
            icon: Icon(Icons.volume_up),
            label: Text('Dinle'),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _typed,
          autofocus: true,
          enabled: _lastOk == null,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'cevabı yaz...',
            filled: true,
            fillColor: _lastOk == true
                ? AppTheme.green.withValues(alpha: 0.15)
                : _lastOk == false
                    ? AppTheme.red.withValues(alpha: 0.15)
                    : AppTheme.surfaceAlt,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onSubmitted: _lastOk == null ? _grade : null,
        ),
      ]),
    );
  }

  // ---- match pairs ----
  Widget _matchPairs() {
    final pairs = _q.pairs;
    final meanings = pairs.map((w) => w.firstMeaning).toList()..shuffle();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('Eşleştir',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const Spacer(),
          if (_pairMistakes > 0)
            Text('$_pairMistakes hata',
                style: TextStyle(
                    color: AppTheme.red,
                    fontWeight: FontWeight.w600,
                    fontSize: 13)),
        ]),
        const SizedBox(height: 4),
        Text('Bir kelimeye ve anlamına dokun',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
        const SizedBox(height: 14),
        Expanded(
          child: ListView(children: [
            for (var i = 0; i < pairs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Expanded(child: _pairTile(pairs[i])),
                  const SizedBox(width: 10),
                  Expanded(child: _pairMeaningTile(meanings[i], pairs)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _pairTile(WordEntry w) {
    final state = _pairMatched.contains(w.id)
        ? _PairState.matched
        : _pairFlash?.split('|').first == w.id
            ? _PairState.wrong
            : _pairSelWord?.id == w.id
                ? _PairState.selected
                : _PairState.idle;
    return _pairCard(
      text: w.w,
      state: state,
      isWord: true,
      onTap: state == _PairState.matched ? null : () => _tapWord(w),
    );
  }

  Widget _pairMeaningTile(String meaning, List<WordEntry> pairs) {
    final owner = pairs.firstWhere((w) => w.firstMeaning == meaning);
    final state = _pairMatched.contains(owner.id)
        ? _PairState.matched
        : _pairFlash == '${owner.id}|$meaning'
            ? _PairState.wrong
            : _pairSelMeaning == meaning
                ? _PairState.selected
                : _PairState.idle;
    return _pairCard(
      text: meaning,
      state: state,
      onTap:
          state == _PairState.matched ? null : () => _tapMeaning(meaning),
    );
  }

  Widget _pairCard({
    required String text,
    required _PairState state,
    VoidCallback? onTap,
    bool isWord = false,
  }) {
    final (bg, edge, fg) = switch (state) {
      _PairState.matched => (
          AppTheme.green.withValues(alpha: 0.15),
          AppTheme.green,
          AppTheme.green
        ),
      _PairState.selected => (
          AppTheme.blue.withValues(alpha: 0.18),
          AppTheme.blue,
          AppTheme.textPrimary
        ),
      _PairState.wrong => (
          AppTheme.red.withValues(alpha: 0.18),
          AppTheme.red,
          AppTheme.textPrimary
        ),
      _ => (AppTheme.surfaceAlt, AppTheme.border, AppTheme.textPrimary),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: edge, width: 2),
        ),
        child: Row(children: [
          if (state == _PairState.matched) ...[
            Icon(Icons.check_circle,
                color: AppTheme.green, size: 18),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isWord ? 15 : 13,
                fontWeight:
                    isWord ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ]),
      ).animate(target: state == _PairState.wrong ? 1 : 0).shakeX(),
    );
  }

  void _tapWord(WordEntry w) {
    ref.read(ttsProvider).speakWord(w);
    if (_pairSelMeaning != null) {
      _tryPair(w, _pairSelMeaning!);
    } else {
      setState(() =>
          _pairSelWord = _pairSelWord?.id == w.id ? null : w);
    }
  }

  void _tapMeaning(String meaning) {
    if (_pairSelWord != null) {
      _tryPair(_pairSelWord!, meaning);
    } else {
      setState(() =>
          _pairSelMeaning = _pairSelMeaning == meaning ? null : meaning);
    }
  }

  void _tryPair(WordEntry w, String meaning) {
    final ok = w.firstMeaning == meaning;
    setState(() {
      if (ok) {
        _pairMatched.add(w.id);
        _pairSelWord = null;
        _pairSelMeaning = null;
        ref.read(sfxProvider).play(Sfx.twinkle);
        if (_pairMatched.length == _q.pairs.length) {
          // all matched — grade each word by whether it erred
          final perfect = _pairMistakes == 0;
          _lastOk = perfect;
          _answeredCount++;
          if (perfect) {
            _correctCount++;
            _xpGained += 10;
            ref.read(progressProvider).addXp(10);
          } else {
            _hearts--;
            if (_hearts <= 0) _failed = true;
          }
          for (final p in _q.pairs) {
            _wordResults[p.id] = perfect;
            ref.read(progressProvider).gradeWord(p.id, perfect);
          }
        }
      } else {
        _pairMistakes++;
        ref.read(sfxProvider).play(Sfx.wrong);
        _pairFlash = '${w.id}|$meaning';
        _pairSelWord = null;
        _pairSelMeaning = null;
        Future.delayed(
            const Duration(milliseconds: 450),
            () => mounted
                ? setState(() => _pairFlash = null)
                : null);
      }
    });
  }

  // ---- sentence scramble (word ordering) ----
  List<String> _sentenceTiles() {
    if (_tiles.isNotEmpty) return _tiles;
    final words = _q.correct
        .replaceAll(RegExp(r"[^\w\s'-]", unicode: true), '')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    _tiles = words..shuffle();
    return _tiles;
  }

  Widget _sentenceScramble() {
    final tiles = _sentenceTiles();
    final built = _picked.map((i) => tiles[i]).join(' ');
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Cümleyi kur',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(_q.sentence,
            style: TextStyle(
                fontSize: 18, color: AppTheme.textMuted)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          constraints: const BoxConstraints(minHeight: 64),
          decoration: BoxDecoration(
            color: _lastOk == true
                ? AppTheme.green.withValues(alpha: 0.15)
                : _lastOk == false
                    ? AppTheme.red.withValues(alpha: 0.15)
                    : AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(children: [
            Expanded(
              child: Text(built.isEmpty ? 'Kelimelere sırayla dokun...' : built,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: built.isEmpty
                          ? AppTheme.textMuted
                          : AppTheme.textPrimary)),
            ),
            IconButton(
                icon: Icon(Icons.backspace_outlined),
                onPressed: _lastOk == null && _picked.isNotEmpty
                    ? () => setState(() => _picked.removeLast())
                    : null),
          ]),
        ),
        const SizedBox(height: 20),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < tiles.length; i++)
            _wordTile(tiles[i], i),
        ]),
      ]),
    );
  }

  Widget _wordTile(String word, int i) {
    final used = _picked.contains(i);
    return InkWell(
      onTap: used || _lastOk != null
          ? null
          : () {
              ref.read(sfxProvider).play(Sfx.key);
              setState(() => _picked.add(i));
            },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: used ? AppTheme.surface : AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: used ? AppTheme.surface : AppTheme.border,
              width: 2),
        ),
        child: Text(word,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: used ? AppTheme.surface : AppTheme.textPrimary)),
      ),
    );
  }

  // ---- scramble ----
  List<String> _scrambleTiles() {
    if (_tiles.isNotEmpty) return _tiles;
    final target = _q.correct.replaceAll(' ', '').toLowerCase();
    final letters = target.split('');
    // a couple decoy letters
    const alpha = 'abcdefghijklmnopqrstuvwxyz';
    final decoys =
        List.generate(2, (_) => alpha[DateTime.now().microsecond % 26]);
    _tiles = [...letters, ...decoys]..shuffle();
    return _tiles;
  }

  Widget _scramble() {
    final w = _q.word;
    final tiles = _scrambleTiles();
    final built = _picked.map((i) => tiles[i]).join();
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Harfleri sırala',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(w.firstMeaning,
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w600)),
        const SizedBox(height: 20),
        // built word display
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _lastOk == true
                ? AppTheme.green.withValues(alpha: 0.15)
                : _lastOk == false
                    ? AppTheme.red.withValues(alpha: 0.15)
                    : AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(children: [
            Expanded(
              child: Text(built.isEmpty ? '...' : built,
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2)),
            ),
            IconButton(
                icon: Icon(Icons.backspace_outlined),
                onPressed: _lastOk == null && _picked.isNotEmpty
                    ? () => setState(() => _picked.removeLast())
                    : null),
          ]),
        ),
        const SizedBox(height: 20),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < tiles.length; i++)
            _tile(tiles[i], i),
        ]),
      ]),
    );
  }

  Widget _tile(String letter, int i) {
    final used = _picked.contains(i);
    return InkWell(
      onTap: used || _lastOk != null
          ? null
          : () {
              ref.read(sfxProvider).play(Sfx.key);
              setState(() => _picked.add(i));
            },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: used ? AppTheme.surface : AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: used ? AppTheme.surface : AppTheme.border, width: 2),
        ),
        child: Text(letter.toUpperCase(),
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: used ? AppTheme.surface : AppTheme.textPrimary)),
      ),
    );
  }

  Widget _buildFooter() {
    // flashcard & after-answer → "Devam"; pending answer → "Kontrol"
    final isFlash = _q.type == QuestionType.flashcard;
    final isPair = _q.type == QuestionType.matchPairs;
    final isScramble = _q.type == QuestionType.scramble;
    final isSentScramble = _q.type == QuestionType.sentenceScramble;
    final targetLen = isScramble
        ? _q.correct.replaceAll(' ', '').length
        : isSentScramble
            ? _sentenceTiles().length
            : 0;
    final canCheck = _isMc
        ? _selected != null
        : (isScramble || isSentScramble)
            ? _picked.length == targetLen
            : _typed.text.isNotEmpty;
    final disabledForPair = isPair && _lastOk == null;

    Color banner = Colors.transparent;
    String? bannerText;
    IconData? bannerIcon;
    if (_lastOk == true) {
      banner = AppTheme.green.withValues(alpha: 0.15);
      bannerText = 'Doğru!';
      bannerIcon = Icons.check_circle;
    } else if (_lastOk == false) {
      banner = AppTheme.red.withValues(alpha: 0.15);
      bannerText = 'Doğru cevap: ${_q.correct}';
      bannerIcon = Icons.cancel;
    }

    return Container(
      color: banner,
      padding: const EdgeInsets.all(16),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (bannerText != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Icon(bannerIcon,
                    color: _lastOk! ? AppTheme.green : Colors.red),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(bannerText,
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16))),
              ]),
            ),
          DuoButton(
            color: _lastOk == null
                ? AppTheme.green
                : _lastOk!
                    ? AppTheme.green
                    : AppTheme.red,
            onPressed: isFlash
                ? _next
                : disabledForPair
                    ? null
                    : _lastOk != null
                        ? _next
                        : canCheck
                            ? () => _grade(_isMc
                                ? _selected!
                                : isScramble
                                    ? _picked.map((i) => _tiles[i]).join()
                                    : isSentScramble
                                        ? _picked
                                            .map((i) => _tiles[i])
                                            .join(' ')
                                        : _typed.text)
                            : null,
            child: Text(
              isFlash || _lastOk != null ? 'DEVAM' : 'KONTROL',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: Colors.white),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _resultScreen() {
    final acc =
        _answeredCount == 0 ? 0 : (_correctCount / _answeredCount * 100).round();
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              colors: const [
                AppTheme.green, AppTheme.gold, AppTheme.blue,
                AppTheme.purple, AppTheme.orange,
              ],
            ),
          ),
          Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.emoji_events, size: 96, color: AppTheme.gold)
                .animate()
                .scaleXY(begin: 0.3, end: 1.0, duration: 500.ms,
                    curve: Curves.elasticOut)
                .fadeIn(),
            const SizedBox(height: 8),
            Text('Seviye tamamlandı!',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                Icon(Icons.star,
                    size: 44,
                    color: i < _stars ? AppTheme.gold : AppTheme.border)
                    .animate(delay: (200 + i * 150).ms)
                    .scaleXY(begin: 0.0, end: 1.0, duration: 400.ms,
                        curve: Curves.easeOutBack),
            ]),
            const SizedBox(height: 16),
            _resultChip(Icons.bolt, 'Puan', '+$_xpGained', Colors.amber),
            _resultChip(Icons.gps_fixed, 'Doğruluk', '%$acc', Colors.blue),
            _resultChip(Icons.check_circle, 'Doğru',
                '$_correctCount/$_answeredCount', Colors.green),
            if (_maxCombo >= 3)
              _resultChip(Icons.local_fire_department, 'En iyi kombo',
                  'x$_maxCombo', AppTheme.orange),
            const SizedBox(height: 24),
            DuoButton(
              expand: false,
              padding: const EdgeInsets.symmetric(horizontal: 56),
              onPressed: () => Navigator.of(context).pop(),
              child: Text('DEVAM',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      color: Colors.white)),
            ),
          ]),
          ),
        ]),
      ),
    );
  }

  Widget _resultChip(IconData icon, String label, String value, Color color) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Chip(
          avatar: Icon(icon, color: color),
          label: Text('$label: $value'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      );

  Widget _failScreen() => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.heart_broken, size: 96, color: Colors.red),
            const SizedBox(height: 16),
            Text('Kalplerin bitti!',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            Text('Biraz daha pratik yapıp tekrar dene.'),
            const SizedBox(height: 24),
            DuoButton(
              expand: false,
              padding: const EdgeInsets.symmetric(horizontal: 48),
              color: AppTheme.blue,
              onPressed: () {
                setState(() {
                  _hearts = widget.legendary ? 3 : 5;
                  _qi = 0;
                  _xpGained = 0;
                  _answeredCount = 0;
                  _correctCount = 0;
                  _combo = 0;
                  _failed = false;
                  _lastOk = null;
                  _selected = null;
                  _wordResults.clear();
                  _loading = true;
                });
                _load();
              },
              child: Text('TEKRAR DENE',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      color: Colors.white)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Geri dön'),
            ),
          ]),
        ),
      );
}
