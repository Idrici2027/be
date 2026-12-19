import 'dart:math' as math;
import 'dart:typed_data';

import 'package:beapp/audio_analysis.dart';
import 'package:beapp/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the Arabic RTL home screen and honest audio controls',
      (tester) async {
    await tester.pumpWidget(const MantiqAlTayrApp());

    expect(find.text('﴿وَعُلِّمْنَا مَنطِقَ الطَّيْرِ﴾'), findsOneWidget);
    expect(find.text('تسجيل صوت الطير'), findsOneWidget);
    expect(find.text('توليد صوت الطير'), findsOneWidget);
    expect(find.byKey(const Key('spectrum-3d-view')), findsOneWidget);

    await tester.tap(find.byKey(const Key('generate-control')));
    await tester.pump();
    expect(
        find.text(
            'محرك توليد أصوات الطيور غير متاح حاليًا؛ لم يتم إنشاء أي صوت.'),
        findsOneWidget);
  });

  test('extracts a non-empty spectrum from valid PCM WAV samples', () {
    const sampleRate = 22050;
    const sampleCount = 2048;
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
      final sample =
          (math.sin(2 * math.pi * 440 * i / sampleRate) * 18000).round();
      view.setInt16(44 + i * 2, sample, Endian.little);
    }

    final spectrum = WavSpectrumAnalyzer.analyze(wav);
    expect(spectrum.frames, isNotEmpty);
    expect(spectrum.binCount, 64);
    expect(spectrum.duration.inMilliseconds, greaterThan(0));
    expect(
        spectrum.frames
            .expand((frame) => frame)
            .reduce((a, b) => a > b ? a : b),
        closeTo(1, 1e-9));
  });

  test('rejects invalid or empty audio instead of fabricating a spectrum', () {
    expect(() => WavSpectrumAnalyzer.analyze(Uint8List(16)),
        throwsFormatException);
  });
}
