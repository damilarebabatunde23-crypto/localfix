import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

/// Synthesizes energetic, low-latency PCM WAV sound effects for EVERY LocalFix Live Gift
/// (100% Fix & Trade themed — plays instantly on Android, iOS, Web & Desktop with zero network delay).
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
      final wav = _cache.putIfAbsent(key, () => _generateWav(key));
      await _player.stop();
      await _player.setVolume(1.0);
      await _player.play(BytesSource(wav));
    } catch (_) {
      // Ignore audio errors on platforms without audio output
    }
  }

  String _resolveProfile(String giftName, String tier) {
    final n = giftName.toLowerCase();
    if (n.contains('jet') || n.contains('plane')) return 'plane';
    if (n.contains('saw')) return 'saw';
    if (n.contains('truck') || n.contains('van') || n.contains('car')) return 'truck';
    if (n.contains('hammer')) return 'hammer';
    if (n.contains('wrench')) return 'wrench';
    if (n.contains('screwdriver') || n.contains('screw')) return 'screwdriver';
    if (n.contains('torch') || n.contains('weld') || n.contains('fire')) return 'torch';
    if (n.contains('toolbox') || n.contains('box')) return 'toolbox';
    if (n.contains('drill') || n.contains('bolt') || n.contains('electric')) return 'drill';
    if (n.contains('paint') || n.contains('roller')) return 'paint';
    if (n.contains('solar') || n.contains('sun')) return 'solar';
    if (n.contains('crane')) return 'crane';
    if (n.contains('tape') || n.contains('measure')) return 'tape';
    if (tier == 'mega' || n.contains('workshop') || n.contains('excavator') || n.contains('city')) {
      return 'mega';
    }
    return 'toolbox';
  }

  Uint8List _generateWav(String profile) {
    final double durationSec = switch (profile) {
      'mega' => 1.85,
      'plane' => 1.65,
      'saw' => 1.55,
      'truck' => 1.5,
      'crane' => 1.4,
      'torch' => 1.35,
      'solar' => 1.35,
      'drill' => 1.25,
      'toolbox' => 1.2,
      'paint' => 1.15,
      'hammer' => 1.15,
      'wrench' => 1.1,
      'screwdriver' => 1.05,
      _ => 0.95,
    };
    final int numSamples = (_sampleRate * durationSec).round();
    final samples = Int16List(numSamples);
    final rng = math.Random(42);

    for (int i = 0; i < numSamples; i++) {
      final t = i / _sampleRate;
      final progress = i / numSamples;
      double v = 0.0;

      switch (profile) {
        case 'plane':
          final freq = 180.0 + 740.0 * math.pow(progress, 1.3);
          final env = math.sin(progress * math.pi).clamp(0.0, 1.0);
          final turbine = math.sin(2 * math.pi * freq * t) * 0.45 +
              math.sin(2 * math.pi * freq * 1.5 * t) * 0.22;
          final whoosh = (rng.nextDouble() * 2 - 1) * 0.25 * math.sin(progress * math.pi);
          final chord = progress > 0.55
              ? (math.sin(2 * math.pi * 523.25 * t) +
                      math.sin(2 * math.pi * 659.25 * t) +
                      math.sin(2 * math.pi * 783.99 * t)) *
                  0.16 *
                  (1.0 - progress) *
                  2.2
              : 0.0;
          v = (turbine + whoosh) * env + chord;
          break;

        case 'saw':
          final stroke = (math.sin(2 * math.pi * 4.0 * t) * 0.5 + 0.5);
          final baseFreq = 140.0 + stroke * 185.0;
          final phase = (t * baseFreq) % 1.0;
          final sawtooth = (2.0 * phase - 1.0) * 0.48;
          final teeth = math.sin(2 * math.pi * (baseFreq * 3.2) * t) * 0.22;
          final woodRasp = (rng.nextDouble() * 2 - 1) * 0.28 * stroke;
          final env = (1.0 - math.pow(progress, 3.0)).clamp(0.0, 1.0);
          final finishPing = progress > 0.78
              ? math.sin(2 * math.pi * 1046.5 * t) * 0.35 * (1.0 - progress) * 4.5
              : 0.0;
          v = (sawtooth + teeth + woodRasp) * env + finishPing;
          break;

        case 'truck':
          final revFreq = progress < 0.35
              ? 85.0 + (progress / 0.35) * 240.0
              : (progress < 0.55
                  ? 150.0 + ((progress - 0.35) / 0.2) * 220.0
                  : 180.0 + ((progress - 0.55) / 0.45) * 480.0);
          final phase = (t * revFreq) % 1.0;
          final engine = (2.0 * phase - 1.0) * 0.42 + math.sin(2 * math.pi * revFreq * 2 * t) * 0.25;
          final horn = (progress > 0.65 && progress < 0.92)
              ? (math.sin(2 * math.pi * 392.0 * t) + math.sin(2 * math.pi * 493.88 * t)) * 0.25
              : 0.0;
          final env = math.min(1.0, progress * 12) * (1.0 - math.pow(progress, 2.8));
          v = (engine * env) + horn;
          break;

        case 'hammer':
          double strike(double start) {
            if (t < start) return 0.0;
            final dt = t - start;
            final decay = math.exp(-dt * 14.0);
            return (math.sin(2 * math.pi * 420 * dt) * 0.5 +
                    math.sin(2 * math.pi * 880 * dt) * 0.35 +
                    math.sin(2 * math.pi * 1340 * dt) * 0.2 +
                    (rng.nextDouble() * 2 - 1) * 0.3 * math.exp(-dt * 40.0)) *
                decay;
          }
          v = strike(0.0) + strike(0.28) + strike(0.56);
          break;

        case 'wrench':
          // Energetic ratchet click-click-click-clack + tighten lock chime!
          double click(double start, double pitch) {
            if (t < start) return 0.0;
            final dt = t - start;
            return (math.sin(2 * math.pi * pitch * dt) * 0.55 +
                    (rng.nextDouble() * 2 - 1) * 0.35 * math.exp(-dt * 65.0)) *
                math.exp(-dt * 26.0);
          }
          v = click(0.0, 950) +
              click(0.14, 1080) +
              click(0.28, 1220) +
              click(0.42, 1380) +
              click(0.60, 740) +
              click(0.76, 1568);
          break;

        case 'screwdriver':
          // Rapid spinning screw-drive + crisp lock chime
          final spinFreq = 320.0 + 420.0 * progress;
          final mod = (math.sin(2 * math.pi * 18 * t) * 0.5 + 0.5);
          final spin = math.sin(2 * math.pi * spinFreq * t) * 0.42 * mod * (1.0 - progress * 0.5);
          final lock = progress > 0.72
              ? math.sin(2 * math.pi * 1318.5 * t) * 0.45 * math.exp(-(t - 0.75) * 10)
              : 0.0;
          v = spin + lock;
          break;

        case 'torch':
          // Sizzling welding arc crackle + rising flame whoosh
          final crackle = (rng.nextDouble() * 2 - 1) * (0.45 * (0.5 + 0.5 * math.sin(2 * math.pi * 24 * t)));
          final arcHum = math.sin(2 * math.pi * (120 + 60 * math.sin(2 * math.pi * 7 * t)) * t) * 0.32;
          final env = math.sin(progress * math.pi).clamp(0.0, 1.0);
          v = (crackle + arcHum) * env;
          break;

        case 'drill':
          final whirFreq = 260.0 + 380.0 * math.sin(2 * math.pi * 9 * t).abs();
          final whir = math.sin(2 * math.pi * whirFreq * t) * 0.32;
          final step = (progress * 6).floor().clamp(0, 5);
          const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98];
          final noteEnv = math.exp(-((progress * 6) - step) * 4.5);
          final arp = math.sin(2 * math.pi * notes[step] * t) * 0.45 * noteEnv;
          v = (whir * (1.0 - progress * 0.5)) + arp;
          break;

        case 'paint':
          // Playful sweeping brush swoosh + ascending bright melody
          final swoosh = (rng.nextDouble() * 2 - 1) * 0.22 * math.sin(2 * math.pi * 3 * t).abs();
          final sweepTone = math.sin(2 * math.pi * (440 + 440 * math.sin(progress * math.pi)) * t) * 0.42;
          final env = math.sin(progress * math.pi).clamp(0.0, 1.0);
          v = (swoosh + sweepTone) * env;
          break;

        case 'solar':
          // Warm rising solar power-up shimmer chord
          final rise = 330.0 + 660.0 * progress;
          final shimmer = (math.sin(2 * math.pi * rise * t) * 0.35 +
                  math.sin(2 * math.pi * rise * 1.25 * t) * 0.25 +
                  math.sin(2 * math.pi * rise * 1.5 * t) * 0.2) *
              math.sin(progress * math.pi);
          v = shimmer;
          break;

        case 'crane':
          // Deep hydraulic lift + celebratory construction horn
          final hydro = math.sin(2 * math.pi * (110 + 90 * progress) * t) * 0.35 * (1.0 - progress * 0.4);
          final horn = progress > 0.55
              ? (math.sin(2 * math.pi * 349.23 * t) + math.sin(2 * math.pi * 440.0 * t) + math.sin(2 * math.pi * 523.25 * t)) *
                  0.22 *
                  (1.0 - progress) *
                  2.2
              : 0.0;
          v = hydro + horn;
          break;

        case 'tape':
          // Zip-out + snappy spring recoil
          final zipFreq = progress < 0.55 ? 380.0 + progress * 900.0 : 1200.0 - (progress - 0.55) * 1800.0;
          final zip = math.sin(2 * math.pi * zipFreq.clamp(180, 1600) * t) * 0.45 * math.sin(progress * math.pi);
          final snap = (progress > 0.85) ? (rng.nextDouble() * 2 - 1) * 0.45 * (1.0 - progress) * 6 : 0.0;
          v = zip + snap;
          break;

        case 'mega':
          const fanfare = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98];
          final idx = (progress * fanfare.length).floor().clamp(0, fanfare.length - 1);
          final localT = (progress * fanfare.length) - idx;
          final f = fanfare[idx];
          final brass = (math.sin(2 * math.pi * f * t) * 0.42 +
                  math.sin(2 * math.pi * f * 2 * t) * 0.2 +
                  math.sin(2 * math.pi * f * 0.5 * t) * 0.22) *
              math.exp(-localT * 1.4);
          final sparkle = math.sin(2 * math.pi * (f * 3) * t) * 0.14 * math.sin(progress * math.pi);
          final tail = (1.0 - math.pow(progress, 4.0)).clamp(0.0, 1.0);
          v = (brass + sparkle) * tail;
          break;

        default:
          // Pro Toolbox / energetic coin cascade
          const notes = [587.33, 783.99, 987.77, 1174.66, 1567.98];
          final idx = (progress * notes.length).floor().clamp(0, notes.length - 1);
          final localT = (progress * notes.length) - idx;
          final f = notes[idx];
          v = (math.sin(2 * math.pi * f * t) * 0.5 + math.sin(2 * math.pi * f * 2 * t) * 0.22) *
              math.exp(-localT * 2.4);
      }

      samples[i] = (v.clamp(-0.98, 0.98) * 32767).round();
    }

    return _encodePcm16Wav(samples, _sampleRate);
  }

  Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final byteData = ByteData(44 + dataSize);
    void writeString(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeString(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeString(8, 'WAVE');
    writeString(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeString(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    int offset = 44;
    for (int i = 0; i < samples.length; i++) {
      byteData.setInt16(offset, samples[i], Endian.little);
      offset += 2;
    }
    return byteData.buffer.asUint8List();
  }
}
