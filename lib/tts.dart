import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart'
    show rootBundle, AssetManifest;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'edge_tts.dart';
import 'models.dart';

/// Speech service: on-device Pocket TTS via sherpa-onnx (MIT, Kyutai).
/// Zero-shot voice cloning — each persona is a bundled reference wav
/// (gender x age grid). Generated wavs are cached on disk so repeats
/// are instant. Falls back to the system TTS if the model is
/// unavailable (e.g. web).
class TtsService {
  final FlutterTts _fallback = FlutterTts();
  final AudioPlayer _player = AudioPlayer();
  sherpa.OfflineTts? _tts;
  bool _ready = false;
  bool _british = false;
  Future<void>? _initFuture;

  /// Voice persona = gender x age. Each maps to a bundled reference wav.
  static const List<String> genders = ['f', 'm'];
  static const List<String> ages = ['child', 'young', 'adult', 'elder'];

  static const Map<String, String> genderLabels = {
    'f': 'Kadın',
    'm': 'Erkek',
  };
  static const Map<String, String> ageLabels = {
    'child': 'Çocuk',
    'young': 'Genç',
    'adult': 'Yetişkin',
    'elder': 'Yaşlı',
  };

  String _gender = 'f';
  String _age = 'adult';
  bool onlineVoice = true; // Edge-TTS when network available
  String get gender => _gender;
  String get age => _age;

  String get persona => '${_age}_$_gender';

  /// Transcript of all bundled reference wavs (they share one script).
  static const String _refText =
      'Good morning, little friend. Today we are going to learn some '
      'wonderful new words together. Take a deep breath, relax, and '
      'listen carefully. Every word you learn is a tiny treasure that '
      'stays with you forever. Shall we begin our adventure?';

  /// Loaded reference samples per persona (wav -> Float32List).
  final Map<String, Float32List> _refCache = {};

  Future<void> init() {
    return _initFuture ??= _init();
  }

  Future<void> _init() async {
    await _fallback.setLanguage('en-US');
    await _fallback.setSpeechRate(0.45);
    try {
      sherpa.initBindings();
      final dir = await getApplicationSupportDirectory();
      final modelDir = '${dir.path}/pocket';
      await _copyModelAssets(modelDir);
      _tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            pocket: sherpa.OfflineTtsPocketModelConfig(
              lmFlow: '$modelDir/lm_flow.int8.onnx',
              lmMain: '$modelDir/lm_main.int8.onnx',
              encoder: '$modelDir/encoder.int8.onnx',
              decoder: '$modelDir/decoder.int8.onnx',
              textConditioner: '$modelDir/text_conditioner.int8.onnx',
              vocabJson: '$modelDir/vocab.json',
              tokenScoresJson: '$modelDir/token_scores.json',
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
    final marker = File('$dest/.copied_pocket_int8');
    if (marker.existsSync()) return;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final key in manifest.listAssets()) {
      if (!key.startsWith('assets/tts/pocket/')) continue;
      final rel = key.substring('assets/tts/pocket/'.length);
      final out = File('$dest/$rel');
      await out.parent.create(recursive: true);
      if (!out.existsSync()) {
        final data = await rootBundle.load(key);
        await out.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
    }
    // Drop superseded fp32 variants from earlier installs.
    for (final f in ['encoder.onnx', 'text_conditioner.onnx']) {
      final old = File('$dest/$f');
      if (old.existsSync()) old.deleteSync();
    }
    await marker.create(recursive: true);
  }

  /// Load a persona's reference wav (PCM16 mono) as Float32 samples.
  Future<Float32List?> _refSamples() async {
    final p = persona;
    if (_refCache.containsKey(p)) return _refCache[p];
    try {
      final bytes = await rootBundle
          .load('assets/tts/pocket/refs/$p.wav');
      final u8 =
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      // Locate the 'data' chunk in the RIFF/WAV container.
      var pos = 12;
      while (pos + 8 <= u8.length) {
        final id = String.fromCharCodes(u8.sublist(pos, pos + 4));
        final size = ByteData.sublistView(u8, pos + 4)
            .getUint32(0, Endian.little);
        if (id == 'data') {
          final pcm = ByteData.sublistView(
              u8, pos + 8, pos + 8 + size);
          final out = Float32List(size ~/ 2);
          for (var i = 0; i < out.length; i++) {
            out[i] = pcm.getInt16(i * 2, Endian.little) / 32768.0;
          }
          return _refCache[p] = out;
        }
        pos += 8 + size + (size & 1);
      }
    } catch (_) {}
    return null;
  }

  bool get british => _british;

  /// Kept for compatibility with the accent toggle in settings —
  /// switches the system-TTS fallback language.
  Future<void> setAccent(bool british) async {
    _british = british;
    await _fallback.setLanguage(british ? 'en-GB' : 'en-US');
  }

  /// Pick a voice persona (gender x age).
  void setVoice({String? gender, String? age}) {
    if (gender != null && genders.contains(gender)) _gender = gender;
    if (age != null && ages.contains(age)) _age = age;
  }

  /// Online (Edge-TTS) voice + prosody per persona.
  static const Map<String, (String, String, String)> _edgeVoices = {
    'child_f': ('en-US-AnaNeural', '+0Hz', '+0%'),
    'child_m': ('en-US-GuyNeural', '+80Hz', '+0%'),
    'young_f': ('en-GB-LibbyNeural', '+0Hz', '+0%'),
    'young_m': ('en-GB-RyanNeural', '+0Hz', '+0%'),
    'adult_f': ('en-US-AriaNeural', '+0Hz', '+0%'),
    'adult_m': ('en-US-ChristopherNeural', '+0Hz', '+0%'),
    'elder_f': ('en-GB-SoniaNeural', '-30Hz', '-15%'),
    'elder_m': ('en-US-DavisNeural', '-40Hz', '-15%'),
  };

  /// Turkish online voices (meanings, dialogs).
  String get _trVoice =>
      _gender == 'm' ? 'tr-TR-AhmetNeural' : 'tr-TR-EmelNeural';

  /// Turkish text — Edge voice online, system TTS offline.
  Future<void> speakTr(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    if (onlineVoice) {
      final mp3 = await EdgeTts.synthesize(t, voice: _trVoice);
      if (mp3 != null) return _playBytes(mp3, 'tr_${t.hashCode}');
    }
    await _fallback.setLanguage('tr-TR');
    await _fallback.speak(t);
    await _fallback.setLanguage(british ? 'en-GB' : 'en-US');
  }

  /// Word pronunciation — generated and cached per word+persona.
  Future<void> speakWord(WordEntry w) =>
      _speak(w.w, cacheKey: 'w_${w.id}');

  /// Example sentence audio.
  Future<void> speakExample(WordEntry w, int index) => _speak(
      index < w.ex.length ? w.ex[index].en : '',
      cacheKey: 'e${index}_${w.id}');

  /// Arbitrary text (collocations, options, dialogs).
  Future<void> speak(String text) => _speak(text);

  Future<void> _playBytes(Uint8List bytes, String key) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/tts_${key}_$persona.mp3');
    await file.writeAsBytes(bytes, flush: true);
    await _player.setFilePath(file.path);
    unawaited(_player.play());
  }

  Future<void> _speak(String text, {String? cacheKey}) async {
    final t = text.trim();
    if (t.isEmpty) return;
    try {
      final dir = await getTemporaryDirectory();
      final key = '${dir.path}/tts_${cacheKey ?? t.hashCode}_$persona';
      final mp3 = File('$key.mp3');
      if (mp3.existsSync()) {
        await _player.setFilePath(mp3.path);
        unawaited(_player.play());
        return;
      }
      // Online HQ engine first.
      if (onlineVoice) {
        final v = _edgeVoices[persona];
        final bytes = await EdgeTts.synthesize(t,
            voice: v?.$1 ?? 'en-US-AriaNeural',
            pitch: v?.$2 ?? '+0Hz',
            rate: v?.$3 ?? '+0%');
        if (bytes != null) {
          return await _playBytes(bytes, '${cacheKey ?? t.hashCode}');
        }
      }
      if (!_ready || _tts == null) {
        await _fallback.speak(t);
        return;
      }
      final file = File('$key.wav');
      if (!file.existsSync()) {
        final ref = await _refSamples();
        if (ref == null) {
          await _fallback.speak(t);
          return;
        }
        final audio = _tts!.generateWithConfig(
          text: t,
          config: sherpa.OfflineTtsGenerationConfig(
            referenceAudio: ref,
            referenceSampleRate: 24000,
            referenceText: _refText,
            numSteps: 16,
          ),
        );
        if (audio.samples.isEmpty) {
          await _fallback.speak(t);
          return;
        }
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
