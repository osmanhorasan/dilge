import 'package:flutter_test/flutter_test.dart';
import 'package:dilge/quiz.dart';
import 'package:dilge/models.dart';

void main() {
  test('checkTyped normalizes input', () {
    final e = QuizEngine();
    expect(e.checkTyped('Library', 'library'), isTrue);
    expect(e.checkTyped('  the Sun ', 'sun'), isTrue);
    expect(e.checkTyped('aeroplane!', 'aeroplane'), isTrue);
    expect(e.checkTyped('plane', 'aeroplane'), isFalse);
  });

  test('WordEntry parses dataset json', () {
    final e = WordEntry.fromJson({
      'w': 'library', 'uk': '/x/', 'us': '/y/',
      'senses': [{'pos': 'n.', 'zh': 'kütüphane', 'en': 'A place'}],
      'ex': [{'en': 'Go.', 'zh': 'Git.'}],
      'col': ['public library｜halk kütüphanesi'],
      'cefr': 'A1', 'topic': 'education', 'id': 'library', 'm': 31,
    });
    expect(e.firstMeaning, 'kütüphane');
    expect(e.imagePath, 'assets/img/library.webp');
  });
}
