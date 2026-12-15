import 'dart:typed_data';

import 'package:edge_tts/edge_tts.dart' as edge;

/// Microsoft Edge "Read Aloud" TTS — studio-quality voices, free, no key.
/// Wraps the `edge_tts` package (which handles the v2 auth token and
/// clock-skew retries). Returns mp3 bytes; the caller caches them on
/// disk so repeat plays need no network. Null on any failure — caller
/// falls back to the offline engine.
class EdgeTts {
  /// Synthesize [text] and return mp3 bytes, or null on failure.
  /// [pitch] in Hz (e.g. '+40Hz', '-30Hz'), [rate] in % (e.g. '-15%').
  static Future<Uint8List?> synthesize(
    String text, {
    required String voice,
    String pitch = '+0Hz',
    String rate = '+0%',
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      return await edge
          .Communicate(
              text: text, voice: voice, pitch: pitch, rate: rate)
          .toBytes()
          .timeout(timeout);
    } catch (_) {
      return null;
    }
  }
}
