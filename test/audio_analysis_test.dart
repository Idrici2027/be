import 'dart:math' as math;
import 'dart:typed_data';

import 'package:beapp/audio_analysis.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('measures a real 440 Hz PCM tone and calibrated relative dBFS values',
      () {
    final spectrum = WavSpectrumAnalyzer.analyze(_pcm16Wav(
      sampleRate: 22050,
      sampleCount: 8192,
      sampleAt: (index, rate) =>
          (math.sin(2 * math.pi * 440 * index / rate) * 18000).round(),
    ));

    expect(spectrum.frames, hasLength(greaterThan(0)));
    expect(spectrum.binCount, 64);
    expect(spectrum.duration.inMilliseconds, 371);
    expect(spectrum.hasSignal, isTrue);
    expect(spectrum.peakFrequencyHz, closeTo(440, 25));
    expect(spectrum.peakLevelDbfs, closeTo(-5.2, 0.4));
    expect(spectrum.rmsDbfs, closeTo(-8.2, 0.4));
    expect(
      spectrum.frames.expand((frame) => frame).reduce((a, b) => a > b ? a : b),
      closeTo(1, 1e-9),
    );
  });

  test('silence remains a silent WAV, not a fabricated analysis', () {
    final spectrum = WavSpectrumAnalyzer.analyze(_pcm16Wav(
      sampleRate: 22050,
      sampleCount: 2048,
      sampleAt: (_, __) => 0,
    ));

    expect(spectrum.hasSignal, isFalse);
    expect(spectrum.peakFrequencyHz, isNull);
    expect(spectrum.peakLevelDbfs, isNull);
    expect(spectrum.rmsDbfs, isNull);
    expect(spectrum.frames.expand((frame) => frame), everyElement(0));
  });

  test('rejects malformed or truncated WAV input', () {
    expect(
      () => WavSpectrumAnalyzer.analyze(Uint8List(16)),
      throwsFormatException,
    );
    expect(
      () => WavSpectrumAnalyzer.analyze(
        _pcm16Wav(
          sampleRate: 22050,
          sampleCount: 128,
          sampleAt: (_, __) => 1,
        ).sublist(0, 47),
      ),
      throwsFormatException,
    );
  });
}

Uint8List _pcm16Wav({
  required int sampleRate,
  required int sampleCount,
  required int Function(int index, int sampleRate) sampleAt,
}) {
  final dataBytes = sampleCount * 2;
  final wav = Uint8List(44 + dataBytes);
  final view = ByteData.sublistView(wav);
  wav.setRange(0, 4, 'RIFF'.codeUnits);
  view.setUint32(4, 36 + dataBytes, Endian.little);
  wav.setRange(8, 12, 'WAVE'.codeUnits);
  wav.setRange(12, 16, 'fmt '.codeUnits);
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little);
  view.setUint16(22, 1, Endian.little);
  view.setUint32(24, sampleRate, Endian.little);
  view.setUint32(28, sampleRate * 2, Endian.little);
  view.setUint16(32, 2, Endian.little);
  view.setUint16(34, 16, Endian.little);
  wav.setRange(36, 40, 'data'.codeUnits);
  view.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < sampleCount; i++) {
    view.setInt16(44 + i * 2, sampleAt(i, sampleRate), Endian.little);
  }
  return wav;
}
