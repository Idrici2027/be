import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:beapp/audio_analysis.dart';
import 'package:beapp/design/tokens.dart';
import 'package:beapp/main.dart';
import 'package:beapp/models/bird_recording.dart';
import 'package:beapp/screens/bird_comparison_screen.dart';
import 'package:beapp/screens/bird_library_screen.dart';
import 'package:beapp/screens/bird_recording_detail_screen.dart';
import 'package:beapp/services/bird_library_store.dart';
import 'package:beapp/widgets/bird_recording_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home screen is Arabic RTL and labels preview honestly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MantiqAlTayrApp());
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byType(Scaffold))),
      TextDirection.rtl,
    );
    expect(find.text('MANTIQ AL-TAYR'), findsOneWidget);
    expect(find.text('عُلِّمْنَا مَنطِقَ الطَّيْرِ'), findsOneWidget);
    expect(find.text('استكشف الصوت، واكتشف أنماطه'), findsOneWidget);
    expect(find.byKey(const Key('spectrum-3d-view')), findsOneWidget);
    expect(find.byKey(const Key('record-control')), findsOneWidget);
    expect(find.byKey(const Key('open-bird-library')), findsOneWidget);
    expect(
      find.text('شبكة معاينة فقط · لا توجد بيانات صوتية بعد'),
      findsOneWidget,
    );
    expect(
      find.text('المحرّك الصوتي غير مدمج بعد؛ لا يتم إنشاء صوت الآن.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('generate-control')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'library selects two real WAV recordings and compares them on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final firstSpectrum = WavSpectrumAnalyzer.analyze(
        _pcm16Wav(sampleRate: 22050, sampleCount: 8192, frequency: 440),
      );
      final secondSpectrum = WavSpectrumAnalyzer.analyze(
        _pcm16Wav(
          sampleRate: 22050,
          sampleCount: 8192,
          frequency: 880,
          amplitude: 9000,
        ),
      );
      final first = _recording(
        id: 'test-bird-first',
        name: 'تسجيل أول',
        audioPath: '/test/first.wav',
        spectrum: firstSpectrum,
      );
      final second = _recording(
        id: 'test-bird-second',
        name: 'تسجيل ثانٍ',
        audioPath: '/test/second.wav',
        spectrum: secondSpectrum,
      );
      final store = _MemoryBirdLibraryStore([first, second]);

      await tester.pumpWidget(
        MaterialApp(
          theme: MantiqTheme.dark,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: BirdLibraryScreen(
              store: store,
              comparisonScreenBuilder: (first, second) => BirdComparisonScreen(
                first: first,
                second: second,
                spectraFuture: Future.value([firstSpectrum, secondSpectrum]),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تسجيل أول'), findsOneWidget);
      expect(find.text('تسجيل ثانٍ'), findsOneWidget);
      await tester.ensureVisible(find.byKey(Key('select-${first.id}')));
      await tester.tap(find.byKey(Key('select-${first.id}')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(Key('select-${second.id}')));
      await tester.tap(find.byKey(Key('select-${second.id}')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('compare-birds')));
      await tester.tap(find.byKey(const Key('compare-birds')));
      await tester.pumpAndSettle();

      expect(find.text('مقارنة تسجيلين'), findsOneWidget);
      expect(find.text('فرق القياس · الثاني − الأول'), findsOneWidget);
      expect(find.byKey(const Key('comparison-panels-row')), findsOneWidget);
      final firstPanelRect = tester.getRect(
        find.byKey(const Key('comparison-panel-first')),
      );
      final secondPanelRect = tester.getRect(
        find.byKey(const Key('comparison-panel-second')),
      );
      expect(firstPanelRect.top, secondPanelRect.top);
      expect(firstPanelRect.left, isNot(secondPanelRect.left));
      final frequencyColor = tester
          .widget<Text>(find.byKey(const Key('difference-value-Hz')))
          .style!
          .color;
      final rmsColor = tester
          .widget<Text>(find.byKey(const Key('difference-value-dBFS')))
          .style!
          .color;
      expect(frequencyColor, const Color(0xFF56D68B));
      expect(rmsColor, const Color(0xFFFF7474));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('recording form clearly exposes the bird photo option', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MantiqTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showBirdRecordingFormDialog(context),
                child: const Text('افتح النموذج'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح النموذج'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('choose-bird-image')), findsOneWidget);
    expect(find.text('إضافة صورة للطائر'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved recording details offers adding a bird photo', (
    tester,
  ) async {
    final spectrum = WavSpectrumAnalyzer.analyze(
      _pcm16Wav(sampleRate: 22050, sampleCount: 8192, frequency: 440),
    );
    final recording = _recording(
      id: 'photo-test-bird',
      name: 'طائر بلا صورة',
      audioPath: '/test/photo.wav',
      spectrum: spectrum,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: MantiqTheme.dark,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: BirdRecordingDetailScreen(
            recording: recording,
            store: _MemoryBirdLibraryStore([recording]),
            spectrumFuture: Future.value(spectrum),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add-bird-photo')), findsOneWidget);
    expect(find.text('إضافة صورة للطائر'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('library asks before deleting a saved recording', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final spectrum = WavSpectrumAnalyzer.analyze(
      _pcm16Wav(sampleRate: 22050, sampleCount: 8192, frequency: 440),
    );
    final recording = _recording(
      id: 'delete-test-bird',
      name: 'طائر للحذف',
      audioPath: '/test/delete.wav',
      spectrum: spectrum,
    );
    final store = _MemoryBirdLibraryStore([recording]);
    await tester.pumpWidget(
      MaterialApp(
        theme: MantiqTheme.dark,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: BirdLibraryScreen(store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete-delete-test-bird')));
    await tester.pumpAndSettle();
    expect(find.text('حذف التسجيل؟'), findsOneWidget);
    expect(
      find.byKey(const Key('confirm-delete-delete-test-bird')),
      findsOneWidget,
    );
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(find.text('طائر للحذف'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-delete-test-bird')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-delete-test-bird')));
    await tester.pumpAndSettle();
    expect(store.records, isEmpty);
    expect(find.text('لا توجد تسجيلات محفوظة بعد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

BirdRecording _recording({
  required String id,
  required String name,
  required String audioPath,
  required AudioSpectrum spectrum,
}) => BirdRecording(
  id: id,
  birdName: name,
  audioPath: audioPath,
  createdAt: DateTime.utc(2026, 1, 1),
  durationMs: spectrum.duration.inMilliseconds,
  sampleRate: spectrum.sampleRate,
  peakFrequencyHz: spectrum.peakFrequencyHz,
  peakLevelDbfs: spectrum.peakLevelDbfs,
  rmsDbfs: spectrum.rmsDbfs,
  hasSignal: spectrum.hasSignal,
);

Uint8List _pcm16Wav({
  required int sampleRate,
  required int sampleCount,
  required double frequency,
  int amplitude = 18000,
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
  for (var index = 0; index < sampleCount; index++) {
    final value =
        (math.sin(2 * math.pi * frequency * index / sampleRate) * amplitude)
            .round();
    view.setInt16(44 + index * 2, value, Endian.little);
  }
  return wav;
}

class _MemoryBirdLibraryStore extends BirdLibraryStore {
  _MemoryBirdLibraryStore(this.records)
    : super(directory: Directory.systemTemp);

  final List<BirdRecording> records;

  @override
  Future<List<BirdRecording>> load() async => List.of(records);

  @override
  Future<void> deleteRecording(String id) async {
    records.removeWhere((record) => record.id == id);
  }
}
