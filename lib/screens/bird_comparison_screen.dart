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

  Future<List<AudioSpectrum>> _loadSpectra() async => Future.wait([
    _loadSpectrum(widget.first.audioPath),
    _loadSpectrum(widget.second.audioPath),
  ]);

  Future<AudioSpectrum> _loadSpectrum(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const FileSystemException('ملف WAV غير موجود.');
    }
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
              final panelHeight = constraints.maxWidth < 380 ? 174.0 : 205.0;
              return SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'التسجيلان معروضان جنباً إلى جنب. الاسم والصورة من اختيار المستخدم، ولا يستنتج التطبيق نوع الطائر.',
                      style: TextStyle(
                        color: MantiqColors.secondary,
                        fontSize: 11,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      key: const Key('comparison-panels-row'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _ComparisonPanel(
                            key: const Key('comparison-panel-first'),
                            recording: widget.first,
                            spectrum: spectra[0],
                            accent: const Color(0xFF48A8E6),
                            chartHeight: panelHeight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ComparisonPanel(
                            key: const Key('comparison-panel-second'),
                            recording: widget.second,
                            spectrum: spectra[1],
                            accent: const Color(0xFFE0B96F),
                            chartHeight: panelHeight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _DifferenceSummary(first: spectra[0], second: spectra[1]),
                    const SizedBox(height: 10),
                    const Text(
                      'الأخضر يعني أن قياس التسجيل الثاني أعلى، والأحمر أنه أقل؛ اللون لا يقيّم جودة الطائر أو التسجيل. كل سطح طيفي مطبّع داخل تسجيله، فلا تقارن ارتفاع السطحين كشدّة مطلقة. قيم dBFS تتأثر بكسب الميكروفون والمسافة والبيئة وليست معايرة صوتية.',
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
    super.key,
    required this.recording,
    required this.spectrum,
    required this.accent,
    required this.chartHeight,
  });

  final BirdRecording recording;
  final AudioSpectrum spectrum;
  final Color accent;
  final double chartHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: MantiqColors.raised,
        border: Border.all(color: accent.withValues(alpha: 0.48)),
        borderRadius: BorderRadius.circular(MantiqCorners.subtle),
      ),
      padding: const EdgeInsets.all(7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(MantiqCorners.subtle),
            child: BirdPhotoCover(
              imagePath: recording.imagePath,
              title: recording.birdName,
              height: 94,
            ),
          ),
          const SizedBox(height: 6),
          AudioInstrument(
            compact: true,
            frames: spectrum.hasSignal
                ? spectrum.frames
                : const <List<double>>[],
            hasSavedSample: true,
            sampleRate: spectrum.sampleRate,
            duration: spectrum.duration,
            isRecording: false,
            isPlaying: false,
            playbackPosition: Duration.zero,
            height: chartHeight,
          ),
          const SizedBox(height: 8),
          _PanelMetric(
            label: 'قمة التردد',
            value: spectrum.peakFrequencyHz == null
                ? 'غير متاح'
                : '${spectrum.peakFrequencyHz!.round()} Hz',
          ),
          _PanelMetric(
            label: 'RMS',
            value: spectrum.rmsDbfs == null
                ? 'غير متاح'
                : '${spectrum.rmsDbfs!.toStringAsFixed(1)} dBFS',
          ),
          _PanelMetric(label: 'المدة', value: _duration(spectrum.duration)),
        ],
      ),
    );
  }
}

class _PanelMetric extends StatelessWidget {
  const _PanelMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: MantiqColors.secondary, fontSize: 9),
          ),
        ),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            color: MantiqColors.ink,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

String _duration(Duration duration) =>
    '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';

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
      key: const Key('comparison-differences'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: MantiqColors.plot,
        border: Border.all(color: MantiqColors.rule),
        borderRadius: BorderRadius.circular(MantiqCorners.subtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'فرق القياس · الثاني − الأول',
            style: TextStyle(
              color: MantiqColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'إشارة الاتجاه فقط، وليست حكماً على الأفضلية',
            style: TextStyle(color: MantiqColors.quiet, fontSize: 9),
          ),
          const SizedBox(height: 8),
          _DifferenceLine(
            key: const Key('frequency-delta-indicator'),
            label: 'قمة التردد',
            delta: frequencyDelta,
            unit: 'Hz',
            decimals: 0,
          ),
          _DifferenceLine(
            key: const Key('rms-delta-indicator'),
            label: 'RMS المقاس',
            delta: rmsDelta,
            unit: 'dBFS',
            decimals: 1,
          ),
        ],
      ),
    );
  }
}

class _DifferenceLine extends StatelessWidget {
  const _DifferenceLine({
    super.key,
    required this.label,
    required this.delta,
    required this.unit,
    required this.decimals,
  });

  final String label;
  final double? delta;
  final String unit;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final color = delta == null
        ? MantiqColors.quiet
        : delta! > 0
        ? const Color(0xFF56D68B)
        : delta! < 0
        ? const Color(0xFFFF7474)
        : MantiqColors.secondary;
    final icon = delta == null
        ? Icons.remove_rounded
        : delta! > 0
        ? Icons.arrow_upward_rounded
        : delta! < 0
        ? Icons.arrow_downward_rounded
        : Icons.horizontal_rule_rounded;
    final value = delta == null
        ? 'غير متاح'
        : '${delta! > 0 ? '+' : ''}${delta!.toStringAsFixed(decimals)} $unit';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: MantiqColors.secondary,
                fontSize: 11,
              ),
            ),
          ),
          Text(
            key: Key('difference-value-$unit'),
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
