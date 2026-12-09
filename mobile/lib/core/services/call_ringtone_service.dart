import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

/// Synthesizes crisp, zero-asset smartphone ringtones & ringback tones in memory
/// for LocalFix Voice & Video Calls.
class CallRingtoneService {
  static final CallRingtoneService _instance = CallRingtoneService._internal();
  factory CallRingtoneService() => _instance;
  CallRingtoneService._internal();

  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  String _mode = '';

  Uint8List? _incomingWav;
  Uint8List? _outgoingWav;

  /// Plays a melodic looped incoming call ringtone (for the person being called).
  Future<void> playIncomingRingtone() async {
    if (_isPlaying && _mode == 'incoming') return;
    try {
      await stop();
      _incomingWav ??= _buildIncomingRingtoneWav();
      _isPlaying = true;
      _mode = 'incoming';
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(0.95);
      await _player.play(BytesSource(_incomingWav!));
    } catch (_) {
      _isPlaying = false;
      _mode = '';
    }
  }

  /// Plays a classic soft looped outgoing ringback tone ("tuuut... tuuut...") while waiting for answer.
  Future<void> playOutgoingRingback() async {
    if (_isPlaying && _mode == 'outgoing') return;
    try {
      await stop();
      _outgoingWav ??= _buildOutgoingRingbackWav();
      _isPlaying = true;
      _mode = 'outgoing';
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(0.55);
      await _player.play(BytesSource(_outgoingWav!));
    } catch (_) {
      _isPlaying = false;
      _mode = '';
    }
  }

  /// Immediately silences any active ringtone or ringback tone.
  Future<void> stop() async {
    _isPlaying = false;
    _mode = '';
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// Generates a pleasant modern smartphone double-chime ringtone (2.4 seconds loop).
  Uint8List _buildIncomingRingtoneWav() {
    const sampleRate = 16000;
    const durationSec = 2.4;
    final totalSamples = (sampleRate * durationSec).toInt();
    final samples = Int16List(totalSamples);

    // Notes: G5 (784), B5 (988), D6 (1175), G6 (1568) in two bright arpeggio bursts
    const notes = [
      (0.00, 0.14, 784.0),
      (0.14, 0.28, 987.77),
      (0.28, 0.42, 1174.66),
      (0.42, 0.62, 1567.98),
      (0.74, 0.88, 784.0),
      (0.88, 1.02, 987.77),
      (1.02, 1.16, 1174.66),
      (1.16, 1.42, 1567.98),
    ];

    for (int i = 0; i < totalSamples; i++) {
      final t = i / sampleRate;
      double v = 0.0;
      for (final n in notes) {
        if (t >= n.$1 && t < n.$2) {
          final localT = t - n.$1;
          final noteDur = n.$2 - n.$1;
          final env = math.sin(math.pi * (localT / noteDur)).clamp(0.0, 1.0);
          v += env * (0.68 * math.sin(2 * math.pi * n.$3 * t) + 0.22 * math.sin(4 * math.pi * n.$3 * t));
        }
      }
      samples[i] = (v * 24000).round().clamp(-32767, 32767);
    }
    return _encodePcm16Wav(samples, sampleRate);
  }

  /// Generates a classic telephone outgoing ringback tone (440Hz + 480Hz for 1.0s, silence 2.0s).
  Uint8List _buildOutgoingRingbackWav() {
    const sampleRate = 16000;
    const durationSec = 3.0;
    final totalSamples = (sampleRate * durationSec).toInt();
    final samples = Int16List(totalSamples);

    for (int i = 0; i < totalSamples; i++) {
      final t = i / sampleRate;
      if (t < 1.0) {
        // Smooth 20ms fade in/out to prevent clicks
        double env = 1.0;
        if (t < 0.02) env = t / 0.02;
        if (t > 0.98) env = (1.0 - t) / 0.02;
        final tone = 0.5 * math.sin(2 * math.pi * 440.0 * t) + 0.5 * math.sin(2 * math.pi * 480.0 * t);
        samples[i] = (env * tone * 14000).round().clamp(-32767, 32767);
      } else {
        samples[i] = 0;
      }
    }
    return _encodePcm16Wav(samples, sampleRate);
  }

  Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final dataBytes = samples.length * 2;
    final header = ByteData(44);
    header.setUint32(0, 0x52494646, Endian.big); // RIFF
    header.setUint32(4, 36 + dataBytes, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big); // WAVE
    header.setUint32(12, 0x666d7420, Endian.big); // fmt
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, 1, Endian.little); // mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    header.setUint32(36, 0x64617461, Endian.big); // data
    header.setUint32(40, dataBytes, Endian.little);

    final out = Uint8List(44 + dataBytes);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataBytes, samples.buffer.asUint8List());
    return out;
  }
}
