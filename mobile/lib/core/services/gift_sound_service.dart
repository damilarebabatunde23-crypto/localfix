import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

/// Musical Synthesizer for ALL 24 LocalFix Live Gifts!
/// Every single gift has its own unique melody, bassline, chord harmony & celebratory rhythm
/// synthesized cleanly in-memory as 16-bit PCM WAV (zero missing MP3s, 0ms network delay).
class GiftSoundService {
  static final GiftSoundService _instance = GiftSoundService._internal();
  factory GiftSoundService() => _instance;
  GiftSoundService._internal();

  final AudioPlayer _player = AudioPlayer();
  final Map<String, Uint8List> _cache = {};
  static const int _sampleRate = 22050;

  Future<void> playForGift(String giftName, {String tier = 'standard'}) async {
    final key = _resolveProfile(giftName, tier);
    try {
      final wav = _cache.putIfAbsent(key, () => _generateMusicWav(key, tier));
      await _player.stop();
      await _player.setVolume(1.0);
      await _player.play(BytesSource(wav));
    } catch (_) {}
  }

  String _resolveProfile(String giftName, String tier) {
    final n = giftName.toLowerCase();
    if (n.contains('tape')) return 'tape';
    if (n.contains('hex') || n.contains('nut')) return 'hexnut';
    if (n.contains('wrench')) return 'wrench';
    if (n.contains('screw')) return 'screwdriver';
    if (n.contains('hammer')) return 'hammer';
    if (n.contains('plug')) return 'plug';
    if (n.contains('bulb')) return 'bulb';
    if (n.contains('saw')) return 'saw';
    if (n.contains('torch') || n.contains('weld')) return 'torch';
    if (n.contains('paint') || n.contains('roller')) return 'paint';
    if (n.contains('brick') || n.contains('wall')) return 'brick';
    if (n.contains('toolbox')) return 'toolbox';
    if (n.contains('gear')) return 'gear';
    if (n.contains('drill')) return 'drill';
    if (n.contains('ac ') || n.contains('cool')) return 'ac';
    if (n.contains('solar')) return 'solar';
    if (n.contains('inverter')) return 'inverter';
    if (n.contains('crane')) return 'crane';
    if (n.contains('truck')) return 'truck';
    if (n.contains('fire') || n.contains('rig')) return 'fire';
    if (n.contains('jet') || n.contains('plane')) return 'jet';
    if (n.contains('workshop')) return 'workshop';
    if (n.contains('excavator')) return 'excavator';
    if (n.contains('city') || n.contains('grid')) return 'city';
    return tier == 'mega' ? 'city' : (tier == 'epic' ? 'truck' : 'toolbox');
  }

  // Unique musical melody (Hz) + bass root (Hz) + beat style for each of the 24 gifts!
  static const Map<String, ({List<double> notes, double bass, double stepSec, String style})> _tracks = {
    'tape':        (notes: [523.25, 659.25, 783.99, 1046.50], bass: 130.81, stepSec: 0.14, style: 'marimba'),
    'hexnut':      (notes: [587.33, 739.99, 880.00, 1174.66], bass: 146.83, stepSec: 0.13, style: 'pluck'),
    'wrench':      (notes: [440.00, 554.37, 659.25, 880.00, 659.25], bass: 110.00, stepSec: 0.14, style: 'afro'),
    'screwdriver': (notes: [493.88, 622.25, 739.99, 987.77, 739.99], bass: 123.47, stepSec: 0.13, style: 'pluck'),
    'hammer':      (notes: [392.00, 392.00, 493.88, 587.33, 783.99], bass: 98.00, stepSec: 0.15, style: 'perc'),
    'plug':        (notes: [523.25, 622.25, 783.99, 932.33, 1046.50], bass: 130.81, stepSec: 0.13, style: 'synth'),
    'bulb':        (notes: [659.25, 783.99, 987.77, 1318.51, 987.77, 1318.51], bass: 164.81, stepSec: 0.13, style: 'bell'),
    'saw':         (notes: [329.63, 392.00, 493.88, 659.25, 493.88, 783.99], bass: 82.41, stepSec: 0.14, style: 'groove'),
    'torch':       (notes: [440.00, 523.25, 659.25, 880.00, 1046.50, 880.00], bass: 110.00, stepSec: 0.14, style: 'synth'),
    'paint':       (notes: [587.33, 659.25, 783.99, 880.00, 1046.50, 1174.66], bass: 146.83, stepSec: 0.14, style: 'marimba'),
    'brick':       (notes: [349.23, 440.00, 523.25, 698.46, 523.25, 698.46], bass: 87.31, stepSec: 0.15, style: 'perc'),
    'toolbox':     (notes: [523.25, 659.25, 783.99, 659.25, 783.99, 1046.50], bass: 130.81, stepSec: 0.15, style: 'afro'),
    'gear':        (notes: [466.16, 587.33, 698.46, 932.33, 698.46, 932.33], bass: 116.54, stepSec: 0.13, style: 'groove'),
    'drill':       (notes: [392.00, 493.88, 587.33, 783.99, 987.77, 1174.66], bass: 98.00, stepSec: 0.13, style: 'synth'),
    'ac':          (notes: [659.25, 830.61, 987.77, 1318.51, 987.77, 1661.22], bass: 164.81, stepSec: 0.15, style: 'bell'),
    'solar':       (notes: [523.25, 659.25, 783.99, 987.77, 1046.50, 1318.51, 1567.98], bass: 130.81, stepSec: 0.15, style: 'afro'),
    'inverter':    (notes: [440.00, 554.37, 659.25, 880.00, 1108.73, 1318.51, 880.00, 1318.51], bass: 110.00, stepSec: 0.15, style: 'brass'),
    'crane':       (notes: [392.00, 493.88, 587.33, 783.99, 587.33, 783.99, 987.77, 1174.66], bass: 98.00, stepSec: 0.16, style: 'brass'),
    'truck':       (notes: [349.23, 440.00, 523.25, 698.46, 523.25, 698.46, 880.00, 1046.50], bass: 87.31, stepSec: 0.16, style: 'groove'),
    'fire':        (notes: [587.33, 783.99, 587.33, 783.99, 880.00, 1046.50, 1174.66, 1567.98], bass: 146.83, stepSec: 0.15, style: 'brass'),
    'jet':         (notes: [523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98, 1318.51, 1567.98, 2093.00], bass: 130.81, stepSec: 0.17, style: 'fanfare'),
    'workshop':    (notes: [440.00, 554.37, 659.25, 880.00, 659.25, 880.00, 1108.73, 1318.51, 1760.00], bass: 110.00, stepSec: 0.18, style: 'fanfare'),
    'excavator':   (notes: [392.00, 493.88, 587.33, 783.99, 659.25, 783.99, 987.77, 1174.66, 1567.98], bass: 98.00, stepSec: 0.18, style: 'fanfare'),
    'city':        (notes: [523.25, 659.25, 783.99, 1046.50, 987.77, 1046.50, 1318.51, 1567.98, 2093.00, 1567.98, 2093.00], bass: 130.81, stepSec: 0.17, style: 'fanfare'),
  };

  Uint8List _generateMusicWav(String profile, String tier) {
    final track = _tracks[profile] ?? _tracks['toolbox']!;
    final notes = track.notes;
    final stepSec = track.stepSec;
    final tailSec = tier == 'mega' ? 0.65 : (tier == 'epic' ? 0.45 : 0.30);
    final durationSec = (notes.length * stepSec) + tailSec;
    final numSamples = (_sampleRate * durationSec).round();
    final samples = Int16List(numSamples);

    for (int i = 0; i < numSamples; i++) {
      final t = i / _sampleRate;
      final noteIdx = (t / stepSec).floor();
      final double localT = t - (noteIdx * stepSec);
      double v = 0.0;

      // 1. Lead melody note + warm harmonic overtone
      if (noteIdx < notes.length) {
        final f = notes[noteIdx];
        final env = math.min(1.0, localT / 0.012) * math.exp(-localT * (track.style == 'bell' ? 4.5 : 6.2));
        final lead = switch (track.style) {
          'brass' || 'fanfare' =>
              0.55 * math.sin(2 * math.pi * f * t) +
              0.28 * math.sin(2 * math.pi * f * 2 * t) +
              0.15 * math.sin(2 * math.pi * f * 3 * t),
          'synth' || 'groove' =>
              0.52 * math.sin(2 * math.pi * f * t) +
              0.25 * (2.0 * ((t * f) % 1.0) - 1.0) * 0.45,
          'bell' =>
              0.60 * math.sin(2 * math.pi * f * t) +
              0.26 * math.sin(2 * math.pi * f * 2.01 * t),
          _ =>
              0.68 * math.sin(2 * math.pi * f * t) +
              0.22 * math.sin(2 * math.pi * f * 2 * t),
        };
        v += lead * env * 0.52;
      }

      // 2. Celebratory rhythmic bassline + kick thump on alternating beats
      final beatPhase = (t / (stepSec * 2)) % 1.0;
      final bassFreq = (noteIdx % 4 < 2) ? track.bass : track.bass * 1.25;
      final bassEnv = math.exp(-beatPhase * 5.0);
      v += math.sin(2 * math.pi * bassFreq * t) * bassEnv * 0.24;

      // Soft kick drum on beat start
      if (beatPhase < 0.18) {
        final kickFreq = 135.0 * math.exp(-beatPhase * 18.0) + 42.0;
        v += math.sin(2 * math.pi * kickFreq * t) * math.exp(-beatPhase * 22.0) * 0.22;
      }

      // 3. Triumphant final victory chord sustain at the end of the jingle
      final chordStart = (notes.length - 1) * stepSec;
      if (t >= chordStart) {
        final ct = t - chordStart;
        final cEnv = math.min(1.0, ct / 0.02) * math.exp(-ct * 3.2);
        final root = notes.last / 2.0;
        final chord = (math.sin(2 * math.pi * root * t) +
                math.sin(2 * math.pi * (root * 1.25) * t) +
                math.sin(2 * math.pi * (root * 1.5) * t)) *
            0.18;
        v += chord * cEnv;
      }

      samples[i] = (v.clamp(-0.98, 0.98) * 30000).round();
    }

    return _encodeWav(samples, _sampleRate);
  }

  Uint8List _encodeWav(Int16List samples, int sampleRate) {
    final byteRate = sampleRate * 2;
    final dataSize = samples.length * 2;
    final buffer = ByteData(44 + dataSize);

    void writeAscii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little);
    buffer.setUint16(22, 1, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, byteRate, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    buffer.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      buffer.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return buffer.buffer.asUint8List();
  }
}
