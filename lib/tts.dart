import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'models.dart';

/// Speech service: prefers the dataset's recorded studio audio,
/// falls back to the system TTS when a file is missing.
class TtsService {
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();
  bool _british = false;

  Future<void> init() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.1);
  }

  bool get british => _british;

  Future<void> setAccent(bool british) async {
    _british = british;
    await _tts.setLanguage(british ? 'en-GB' : 'en-US');
  }

  /// Word pronunciation: assets/audio/{uk|us}/{id}.ogg
  Future<void> speakWord(WordEntry w) async {
    final dir = _british ? 'uk' : 'us';
    await _play('assets/audio/$dir/${w.id}.ogg', fallback: () => _speak(w.w));
  }

  /// Example sentence audio. index 0 -> ex/{id}.ogg, index 1 -> ex2/{id}.ogg
  /// (ex2 only exists when media bitmask bit 16 is set).
  Future<void> speakExample(WordEntry w, int index) async {
    final path = index == 0
        ? 'assets/audio/ex/${w.id}.ogg'
        : 'assets/audio/ex2/${w.id}.ogg';
    final text = index < w.ex.length ? w.ex[index].en : '';
    if (index == 1 && (w.m & 16) == 0) {
      // no recorded ex2 — read it with TTS instead
      await _speak(text);
      return;
    }
    await _play(path, fallback: () => _speak(text));
  }

  /// Raw text-to-speech (used as fallback and for arbitrary strings).
  Future<void> speak(String text) => _speak(text);

  /// Turkish text via the system TTS (no recorded TR audio exists).
  Future<void> speakTr(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    await _player.stop();
    await _tts.stop();
    await _tts.setLanguage('tr-TR');
    await _tts.speak(t);
    await _tts.setLanguage(_british ? 'en-GB' : 'en-US');
  }

  Future<void> _speak(String text) async {
    if (text.isEmpty) return;
    await _player.stop();
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> _play(String assetPath,
      {required Future<void> Function() fallback}) async {
    try {
      await _tts.stop();
      await _player.setAsset(assetPath);
      await _player.play();
    } catch (_) {
      await fallback();
    }
  }

  Future<void> stop() async {
    await _player.stop();
    await _tts.stop();
  }
}
