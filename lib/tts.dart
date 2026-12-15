import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart'
    show rootBundle, AssetManifest;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'models.dart';

/// Speech service: on-device Kokoro TTS via sherpa-onnx (Apache-2.0).
/// Generates natural multi-voice speech fully offline; generated wavs
/// are cached on disk so repeats are instant. Falls back to the
/// system TTS if the model is unavailable (e.g. web).
class TtsService {
  final FlutterTts _fallback = FlutterTts();
  final AudioPlayer _player = AudioPlayer();
  sherpa.OfflineTts? _tts;
  bool _ready = false;
  int _sid = 1;
  final double _speed = 1.0;
  bool _british = false;
  Future<void>? _initFuture;

  /// Voice personas for the settings picker.
  /// sid = kokoro-en-v0_19 speaker id.
  static const List<(int sid, String name, String desc)> voices = [
    (1, 'Bella', 'Genç kadın'),
    (4, 'Sky', 'Enerjik genç'),
    (2, 'Nicole', 'Olgun kadın'),
    (3, 'Sarah', 'Sakin kadın'),
    (6, 'Michael', 'Yetişkin erkek'),
    (10, 'Lewis', 'Genç erkek'),
    (7, 'Emma', 'İngiliz kadın'),
    (9, 'George', 'İngiliz erkek'),
  ];

  Future<void> init() {
    return _initFuture ??= _init();
  }

  Future<void> _init() async {
    await _fallback.setLanguage('en-US');
    await _fallback.setSpeechRate(0.45);
    try {
      sherpa.initBindings();
      final dir = await getApplicationSupportDirectory();
      final modelDir = '${dir.path}/kokoro';
      await _copyModelAssets(modelDir);
      _tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            kokoro: sherpa.OfflineTtsKokoroModelConfig(
              model: '$modelDir/model.int8.onnx',
              voices: '$modelDir/voices.bin',
              tokens: '$modelDir/tokens.txt',
              dataDir: '$modelDir/espeak-ng-data',
            ),
            numThreads: 2,
          ),
        ),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// sherpa-onnx needs real file paths — copy bundled model assets
  /// to app storage once (marker file skips re-copies).
  Future<void> _copyModelAssets(String dest) async {
    final marker = File('$dest/.copied');
    if (marker.existsSync()) return;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final key in manifest.listAssets()) {
      if (!key.startsWith('assets/tts/kokoro/')) continue;
      final rel = key.substring('assets/tts/kokoro/'.length);
      final out = File('$dest/$rel');
      await out.parent.create(recursive: true);
      if (!out.existsSync()) {
        final data = await rootBundle.load(key);
        await out.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
    }
    await marker.create(recursive: true);
  }

  bool get british => _british;

  /// Kept for compatibility with the accent toggle in settings —
  /// switches the system-TTS fallback language. Voice personas
  /// cover both US and UK accents natively.
  Future<void> setAccent(bool british) async {
    _british = british;
    await _fallback.setLanguage(british ? 'en-GB' : 'en-US');
  }

  /// Pick a voice persona (index into [voices]).
  void setVoice(int index) {
    if (index >= 0 && index < voices.length) {
      _sid = voices[index].$1;
    }
  }

  int get sid => _sid;

  /// Word pronunciation — generated and cached per word+voice.
  Future<void> speakWord(WordEntry w) =>
      _speak(w.w, cacheKey: 'w_${w.id}');

  /// Example sentence audio.
  Future<void> speakExample(WordEntry w, int index) => _speak(
      index < w.ex.length ? w.ex[index].en : '',
      cacheKey: 'e${index}_${w.id}');

  /// Arbitrary text (collocations, options, dialogs).
  Future<void> speak(String text) => _speak(text);

  Future<void> _speak(String text, {String? cacheKey}) async {
    final t = text.trim();
    if (t.isEmpty) return;
    if (!_ready || _tts == null) {
      await _fallback.speak(t);
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/tts_${cacheKey ?? t.hashCode}_s$_sid.wav');
      if (!file.existsSync()) {
        final audio = _tts!
            .generate(text: t, sid: _sid, speed: _speed);
        if (audio.samples.isEmpty) {
          await _fallback.speak(t);
          return;
        }
        await File('${dir.path}/tts_tmp_$_sid.wav').parent
            .create(recursive: true);
        sherpa.writeWave(
          filename: file.path,
          samples: audio.samples,
          sampleRate: audio.sampleRate,
        );
      }
      await _player.setFilePath(file.path);
      unawaited(_player.play());
    } catch (_) {
      await _fallback.speak(t);
    }
  }

  Future<void> stop() => _player.stop();
}
