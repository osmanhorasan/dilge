import 'package:just_audio/just_audio.dart';

/// Low-latency sound effects + ambient focus music.
/// UI sounds use a small pool of players; ambience uses one looping player.
class Sfx {
  static const correct = 'correct';
  static const wrong = 'wrong';
  static const complete = 'complete';
  static const streak = 'streak';
  static const start = 'start';
  static const tap = 'tap';
  static const flip = 'flip';
  static const key = 'key';
  static const page = 'page';
  static const fly = 'fly';
  static const ignite = 'ignite';
  static const twinkle = 'twinkle';
  static const splashDoor = 'splash-door';
  static const splashBurst = 'splash-burst';
  static const voiceHello = 'voice-galaxy-hello';
  static const voiceLit = 'voice-galaxy-lit';

  static const ambienceFiles = {
    'rain': 'amb-rain',
    'sea': 'amb-sea',
    'forest': 'amb-forest',
    'cafe': 'amb-cafe',
    'fire': 'amb-fire',
    'voyage': 'amb-voyage',
    'stars': 'amb-stars',
  };
  static const ambienceNames = {
    'rain': 'Yağmur',
    'sea': 'Deniz',
    'forest': 'Orman',
    'cafe': 'Kafe',
    'fire': 'Şömine',
    'voyage': 'Yolculuk',
    'stars': 'Yıldızlar',
  };

  bool enabled = true;

  final _pool = <String, List<AudioPlayer>>{};
  final _poolIdx = <String, int>{};
  final _ambient = AudioPlayer();
  String? _currentAmbience;

  AudioPlayer _player(String name) {
    final list = _pool.putIfAbsent(name, () => [AudioPlayer()]);
    final i = _poolIdx[name] = ((_poolIdx[name] ?? 0) + 1) % list.length;
    var p = list[i];
    // a sound still playing? grab a spare
    if (p.playing && list.length < 3) {
      p = AudioPlayer();
      list.add(p);
    }
    return p;
  }

  Future<void> play(String name) async {
    if (!enabled) return;
    try {
      final p = _player(name);
      await p.setAsset('assets/sfx/$name.mp3');
      await p.seek(Duration.zero);
      unawaited(p.play());
    } catch (_) {}
  }

  /// Start (or switch) a looping ambience. Pass null to stop.
  Future<void> setAmbience(String? key) async {
    if (key == _currentAmbience) return;
    _currentAmbience = key;
    try {
      if (key == null || !enabled) {
        await _ambient.stop();
        return;
      }
      final file = ambienceFiles[key];
      if (file == null) return;
      await _ambient.setAsset('assets/sfx/$file.mp3');
      await _ambient.setLoopMode(LoopMode.one);
      await _ambient.setVolume(0.35);
      unawaited(_ambient.play());
    } catch (_) {}
  }

  Future<void> stopAmbience() async {
    _currentAmbience = null;
    try {
      await _ambient.stop();
    } catch (_) {}
  }

  void dispose() {
    for (final l in _pool.values) {
      for (final p in l) {
        p.dispose();
      }
    }
    _ambient.dispose();
  }
}

void unawaited(Future<void> f) {}
