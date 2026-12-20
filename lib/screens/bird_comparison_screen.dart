import 'dart:io';

import 'package:flutter/material.dart';

import '../audio_analysis.dart';
import '../design/tokens.dart';
import '../models/bird_recording.dart';
import '../widgets/audio_instrument.dart';
import '../widgets/bird_photo_cover.dart';

class BirdComparisonScreen extends StatefulWidget {
  const BirdComparisonScreen({
    super.key,
    required this.first,
    required this.second,
    this.spectraFuture,
  });

  final BirdRecording first;
  final BirdRecording second;
  final Future<List<AudioSpectrum>>? spectraFuture;

  @override
  State<BirdComparisonScreen> createState() => _BirdComparisonScreenState();
}

class _BirdComparisonScreenState extends State<BirdComparisonScreen> {
  late final Future<List<AudioSpectrum>> _spectraFuture =
      widget.spectraFuture ?? _loadSpectra();

  Future<List<AudioSpectrum>> _loadSpectra() async {
    final results = await Future.wait([
      _loadSpectrum(widget.first.audioPath),
      _loadSpectrum(widget.second.audioPath),
    ]);
    return results;
  }

  Future<AudioSpectrum> _loadSpectrum(String path) async {
    final file = File(path);
    if (!await file.exists())
      throw const FileSystemException('ملف WAV غير موجود.');
    return WavSpectrumAnalyzer.analyze(await file.readAsBytes());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مقارنة تسجيلين')),
      body: FutureBuilder<List<AudioSpectrum>>(
        future: _spectraFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'تعذّر تحليل أحد ملفي WAV؛ لم تُنشأ بيانات بديلة للمقارنة.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: MantiqColors.secondary,
                    height: 1.6,
                  ),
                ),
              ),
            );
          }
          final spectra = snapshot.data!;
          return LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = constraints.maxWidth >= 760;
              final firstPanel = _ComparisonPanel(
                recording: widget.first,
                spectrum: spectra[0],
                accent: const Color(0xFF48A8E6),
              );
              final secondPanel = _ComparisonPanel(
                recording: widget.second,
                spectrum: spectra[1],
                accent: const Color(0xFFE0B96F),
              );
              return SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'النتائج مأخوذة من ملفَي WAV المحفوظين. لا يستنتج التطبيق نوع الطائر.',
                      style: TextStyle(
                        color: MantiqColors.secondary,
                        fontSize: 11,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (sideBySide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: firstPanel),
                          const SizedBox(width: 14),
                          Expanded(child: secondPanel),
                        ],
                      )
                    else ...[
                      firstPanel,
                      const SizedBox(height: 16),
                      secondPanel,
                    ],
                    const SizedBox(height: 16),
                    _DifferenceSummary(
                      first: spectra[0],
                      second: spectra[1],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'كل سطح طيفي مطبّع نسبياً داخل تسجيله لعرض الشكل؛ لا تقارن ارتفاع السطحين كشدّة مطلقة. قيم dBFS تتأثر بكسب الميكروفون والمسافة والبيئة وليست قياساً صوتياً معايراً.',
                      style: TextStyle(
                        color: MantiqColors.quiet,
                        fontSize: 10,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ComparisonPanel extends StatelessWidget {
  const _ComparisonPanel({
    required this.recording,
    required this.spectrum,
    required this.accent,
  });

  final BirdRecording recording;
  final AudioSpectrum spectrum;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: MantiqColors.raised,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(MantiqCorners.subtle),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(MantiqCorners.subtle),
            child: BirdPhotoCover(
              imagePath: recording.imagePath,
              title: recording.birdName,
              height: 112,
            ),
          ),
          const SizedBox(height: 10),
          AudioInstrument(
            frames:
                spectrum.hasSignal ? spectrum.frames : const <List<double>>[],
            hasSavedSample: true,
            sampleRate: spectrum.sampleRate,
            duration: spectrum.duration,
            isRecording: false,
            isPlaying: false,
            playbackPosition: Duration.zero,
            height: 218,
          ),
          const SizedBox(height: 12),
          _MetricLine(
            label: 'قمة التردد المقاسة',
            value: spectrum.peakFrequencyHz == null
                ? 'غير متاح'
                : '${spectrum.peakFrequencyHz!.round()} Hz',
          ),
          _MetricLine(
            label: 'RMS',
            value: spectrum.rmsDbfs == null
                ? 'غير متاح'
                : '${spectrum.rmsDbfs!.toStringAsFixed(1)} dBFS',
          ),
          _MetricLine(
            label: 'مدة العينة',
            value: _duration(spectrum.duration),
          ),
        ],
      ),
    );
  }

  String _duration(Duration duration) =>
      '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: MantiqColors.secondary,
                  fontSize: 10,
                ),
              ),
            ),
            Text(
              value,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: MantiqColors.ink,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
}

class _DifferenceSummary extends StatelessWidget {
  const _DifferenceSummary({required this.first, required this.second});

  final AudioSpectrum first;
  final AudioSpectrum second;

  @override
  Widget build(BuildContext context) {
    final frequencyDelta =
        first.peakFrequencyHz == null || second.peakFrequencyHz == null
            ? null
            : second.peakFrequencyHz! - first.peakFrequencyHz!;
    final rmsDelta = first.rmsDbfs == null || second.rmsDbfs == null
        ? null
        : second.rmsDbfs! - first.rmsDbfs!;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 13),
      decoration: BoxDecoration(
        color: MantiqColors.plot,
        border: Border.all(color: MantiqColors.rule),
        borderRadius: BorderRadius.circular(MantiqCorners.subtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'فروق القياس بين التسجيلين',
            style: TextStyle(
              color: MantiqColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          _MetricLine(
            label: 'فرق قمة التردد (الثاني − الأول)',
            value: frequencyDelta == null
                ? 'غير متاح'
                : '${frequencyDelta >= 0 ? '+' : ''}${frequencyDelta.round()} Hz',
          ),
          _MetricLine(
            label: 'فرق RMS المقاس (الثاني − الأول)',
            value: rmsDelta == null
                ? 'غير متاح'
                : '${rmsDelta >= 0 ? '+' : ''}${rmsDelta.toStringAsFixed(1)} dBFS',
          ),
        ],
      ),
    );
  }
}
