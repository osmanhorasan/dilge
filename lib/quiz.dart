import 'dart:math';
import 'models.dart';
import 'progress.dart';

enum QuestionType {
  enToTr,
  trToEn,
  listening,
  typing,
  flashcard,
  matchPairs,
  scramble,
  synonym,
  cloze,       // boşluk doldurma (örnek cümle)
  dictation,   // dinle + yaz (gerçek ses)
  collocation, // eşdizim boşluğu
  sentenceScramble, // cümledeki kelimeleri sıraya diz
}

class QuizQuestion {
  final QuestionType type;
  final WordEntry word;
  final List<String> options;
  final String correct;
  /// matchPairs: up to 5 words to pair with meanings.
  final List<WordEntry> pairs;
  /// synonym questions: true = eş anlamlı, false = zıt anlamlı.
  final bool isSynonym;
  /// cloze/dictation/collocation: sentence with ___ placeholder or the
  /// full sentence for dictation.
  final String sentence;
  /// dictation: which example index to voice (0 -> ex, 1 -> ex2).
  final int exampleIndex;

  const QuizQuestion({
    required this.type,
    required this.word,
    required this.options,
    required this.correct,
    this.pairs = const [],
    this.isSynonym = true,
    this.sentence = '',
    this.exampleIndex = 0,
  });
}

/// Builds a lesson from a word pool and grades answers.
/// Question difficulty adapts to each word's SRS stage.
class QuizEngine {
  late final Random _rng;

  QuizEngine({int? seed}) : _rng = seed != null ? Random(seed) : Random();

  List<QuizQuestion> build(List<WordEntry> pool,
      {int maxQuestions = 18,
      Map<String, SrsRecord>? srs,
      bool hardOnly = false,
      bool audioOnly = false}) {
    final words = List<WordEntry>.of(pool)..shuffle(_rng);
    final chosen = words.take(min(9, words.length)).toList();
    final questions = <QuizQuestion>[];

    // flashcards only for unseen words (never in legendary/hard mode)
    final unseen = hardOnly
        ? <WordEntry>[]
        : chosen.where((w) => !(srs?[w.id]?.seen ?? false)).toList();
    for (final w in unseen) {
      questions.add(QuizQuestion(
          type: QuestionType.flashcard,
          word: w,
          options: const [],
          correct: ''));
    }

    for (final w in chosen) {
      questions.add(_makeQuestion(w, pool, srs?[w.id],
          hardOnly: hardOnly, audioOnly: audioOnly));
    }

    // sentence scramble: one per lesson when a long-enough example exists
    final scrambSentence = chosen
        .where((w) =>
            w.ex.isNotEmpty &&
            w.ex.first.en.split(' ').length >= 5 &&
            w.ex.first.en.split(' ').length <= 12)
        .toList();
    if (scrambSentence.isNotEmpty && !audioOnly) {
      final w = scrambSentence[_rng.nextInt(scrambSentence.length)];
      questions.add(QuizQuestion(
        type: QuestionType.sentenceScramble,
        word: w,
        options: const [],
        correct: w.ex.first.en,
        sentence: w.ex.first.zh,
      ));
    }

    // composite questions that don't map to a single word
    if (chosen.length >= 5) {
      questions.add(_matchPairs(chosen));
      final scramb = chosen.where((w) => w.w.length <= 10 && !w.w.contains(' ')).toList();
      if (scramb.isNotEmpty) {
        questions.add(_scramble(scramb[_rng.nextInt(scramb.length)]));
      }
    }
    final synWords = chosen.where((w) => w.syn.isNotEmpty || w.ant.isNotEmpty).toList();
    if (synWords.isNotEmpty && !audioOnly) {
      final w = synWords[_rng.nextInt(synWords.length)];
      questions.add(_synonym(w, pool));
    }

    questions.shuffle(_rng);
    return questions.take(maxQuestions).toList();
  }

  /// Easy types for new words; harder types as SRS stage grows.
  static const _typeTiers = [
    [QuestionType.enToTr, QuestionType.trToEn, QuestionType.cloze],
    [QuestionType.trToEn, QuestionType.listening, QuestionType.cloze,
        QuestionType.collocation],
    [QuestionType.typing, QuestionType.listening, QuestionType.dictation,
        QuestionType.cloze, QuestionType.collocation],
  ];
  static const _hardTypes = [
    QuestionType.typing,
    QuestionType.dictation,
    QuestionType.listening,
    QuestionType.collocation,
    QuestionType.cloze,
  ];
  static const _audioTypes = [
    QuestionType.listening,
    QuestionType.dictation,
  ];

  QuizQuestion _makeQuestion(
      WordEntry w, List<WordEntry> pool, SrsRecord? rec,
      {bool hardOnly = false, bool audioOnly = false}) {
    final stage = rec?.stage ?? 0;
    final tier = audioOnly
        ? _audioTypes
        : hardOnly
            ? _hardTypes
            : _typeTiers[stage.clamp(0, 2)];
    final type = tier[_rng.nextInt(tier.length)];

    switch (type) {
      case QuestionType.enToTr:
        return QuizQuestion(
          type: type,
          word: w,
          options: _distractors(pool, w, (e) => e.firstMeaning),
          correct: w.firstMeaning,
        );
      case QuestionType.trToEn:
        return QuizQuestion(
          type: type,
          word: w,
          options: _distractors(pool, w, (e) => e.w),
          correct: w.w,
        );
      case QuestionType.listening:
        return QuizQuestion(
          type: type,
          word: w,
          options: _distractors(pool, w, (e) => e.w),
          correct: w.w,
        );
      case QuestionType.typing:
        return QuizQuestion(
            type: type, word: w, options: const [], correct: w.w);
      case QuestionType.cloze:
        return _cloze(w, pool,
            hardOnly: hardOnly, audioOnly: audioOnly);
      case QuestionType.dictation:
        return _dictation(w, pool,
            hardOnly: hardOnly, audioOnly: audioOnly);
      case QuestionType.collocation:
        return _collocation(w, pool,
            hardOnly: hardOnly, audioOnly: audioOnly);
      default:
        return QuizQuestion(
          type: QuestionType.enToTr,
          word: w,
          options: _distractors(pool, w, (e) => e.firstMeaning),
          correct: w.firstMeaning,
        );
    }
  }

  /// Replace the word (or an inflected form) in its example sentence with ___.
  String _blankOut(String sentence, String word) {
    final lower = sentence.toLowerCase();
    final wl = word.toLowerCase();
    // exact whole-word match first
    final exact = RegExp('\\b${RegExp.escape(wl)}\\b');
    final m = exact.firstMatch(lower);
    if (m != null) {
      return sentence.replaceRange(m.start, m.end, '_____');
    }
    // inflected form: token sharing a >=4-char stem
    if (wl.length >= 4) {
      final stem = wl.substring(0, 4);
      for (final tok in lower.split(RegExp(r'[^a-z]+'))) {
        if (tok.length >= 4 &&
            (tok.startsWith(stem) || stem.startsWith(tok))) {
          final i = lower.indexOf(tok);
          return sentence.replaceRange(i, i + tok.length, '_____');
        }
      }
    }
    return '';
  }

  QuizQuestion _cloze(WordEntry w, List<WordEntry> pool,
      {bool hardOnly = false, bool audioOnly = false}) {
    if (w.ex.isEmpty) {
      return _makeQuestion(w, pool, null,
          hardOnly: hardOnly, audioOnly: audioOnly);
    }
    final ex = w.ex[_rng.nextInt(w.ex.length)];
    final blanked = _blankOut(ex.en, w.w);
    if (blanked.isEmpty) {
      return _makeQuestion(w, pool, null,
          hardOnly: hardOnly, audioOnly: audioOnly);
    }
    return QuizQuestion(
      type: QuestionType.cloze,
      word: w,
      options: _distractors(pool, w, (e) => e.w),
      correct: w.w,
      sentence: blanked,
    );
  }

  QuizQuestion _dictation(WordEntry w, List<WordEntry> pool,
      {bool hardOnly = false, bool audioOnly = false}) {
    if (w.ex.isEmpty) {
      return _makeQuestion(w, pool, null,
          hardOnly: hardOnly, audioOnly: audioOnly);
    }
    // prefer ex2 (recorded audio) if available, else ex
    final idx = (w.m & 16) != 0 && w.ex.length > 1 ? 1 : 0;
    return QuizQuestion(
      type: QuestionType.dictation,
      word: w,
      options: const [],
      correct: w.ex[idx].en,
      sentence: w.ex[idx].zh, // shown as a hint after grading
      exampleIndex: idx,
    );
  }

  QuizQuestion _collocation(WordEntry w, List<WordEntry> pool,
      {bool hardOnly = false, bool audioOnly = false}) {
    // col entries look like "public library｜halk kütüphanesi"
    final candidates = w.col.where((c) => c.contains('｜')).toList();
    if (candidates.isEmpty) {
      return _makeQuestion(w, pool, null,
          hardOnly: hardOnly, audioOnly: audioOnly);
    }
    final col = candidates[_rng.nextInt(candidates.length)];
    final parts = col.split('｜');
    final blanked = _blankOut(parts[0], w.w);
    if (blanked.isEmpty) {
      return _makeQuestion(w, pool, null,
          hardOnly: hardOnly, audioOnly: audioOnly);
    }
    return QuizQuestion(
      type: QuestionType.collocation,
      word: w,
      options: _distractors(pool, w, (e) => e.w),
      correct: w.w,
      sentence: '$blanked  =  ${parts.length > 1 ? parts[1] : ''}',
    );
  }

  QuizQuestion _matchPairs(List<WordEntry> words) {
    final list = List<WordEntry>.of(words)..shuffle(_rng);
    final five = list.take(5).toList();
    return QuizQuestion(
      type: QuestionType.matchPairs,
      word: five.first,
      options: const [],
      correct: '',
      pairs: five,
    );
  }

  QuizQuestion _scramble(WordEntry w) => QuizQuestion(
        type: QuestionType.scramble,
        word: w,
        options: const [],
        correct: w.w,
      );

  /// "X'in eş/zıt anlamlısı hangisi?" — distractors are other words.
  QuizQuestion _synonym(WordEntry w, List<WordEntry> pool) {
    final useSyn = w.syn.isNotEmpty && (w.ant.isEmpty || _rng.nextBool());
    final correct = useSyn ? w.syn.first : w.ant.first;
    final others = pool
        .where((e) => e.id != w.id && e.w != correct)
        .map((e) => e.w)
        .toSet()
        .toList()
      ..shuffle(_rng);
    final opts = ([correct, ...others.take(3)])..shuffle(_rng);
    return QuizQuestion(
      type: QuestionType.synonym,
      word: w,
      options: opts,
      correct: correct,
      isSynonym: useSyn,
    );
  }

  List<String> _distractors(
      List<WordEntry> pool, WordEntry w, String Function(WordEntry) pick) {
    final others = pool.where((e) => e.id != w.id && pick(e).isNotEmpty).toList()
      ..shuffle(_rng);
    final opts = <String>{pick(w)};
    for (final o in others) {
      if (opts.length >= 4) break;
      opts.add(pick(o));
    }
    final list = opts.toList()..shuffle(_rng);
    return list;
  }

  /// Dictation grading: >= 80% of the target's words must appear
  /// (order-insensitive, punctuation/case ignored).
  bool checkSentence(String input, String correct) {
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z\s]'), '');
    final heard =
        norm(input).split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
    final target =
        norm(correct).split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    if (target.isEmpty) return false;
    final hits = target.where(heard.contains).length;
    return hits / target.length >= 0.8;
  }

  /// Sentence-scramble grading: order-sensitive, punctuation/case ignored.
  bool checkOrder(String input, String correct) {
    String norm(String s) => s
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return norm(input) == norm(correct);
  }

  bool checkTyped(String input, String correct) {
    String norm(String s) => s
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'^(the|a|an)\s+'), '')
        .replaceAll(RegExp(r'[^a-zçğıöşü\s]'), '')
        .trim();
    return norm(input) == norm(correct);
  }
}
