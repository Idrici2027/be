import 'package:flutter/material.dart';

import '../audio_analysis.dart';
import '../design/tokens.dart';

class RecordingControls extends StatelessWidget {
  const RecordingControls({
    super.key,
    required this.isRecording,
    required this.isSaving,
    required this.hasRecording,
    required this.duration,
    required this.liveDbfs,
    required this.onToggle,
  });

  final bool isRecording;
  final bool isSaving;
  final bool hasRecording;
  final Duration duration;
  final double? liveDbfs;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final status = isSaving
        ? 'جارٍ حفظ العينة وتحليلها'
        : isRecording
            ? 'التقاط جارٍ'
            : hasRecording
                ? 'آخر عينة محفوظة على الجهاز'
                : 'جاهز لتسجيل عينة';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              '02',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: MantiqColors.peak,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(width: MantiqSpace.xs),
            const Expanded(
              child: Text(
                'تسجيل عينة',
                style: TextStyle(
                  color: MantiqColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              status,
              textAlign: TextAlign.left,
              style: TextStyle(
                color:
                    isRecording ? MantiqColors.recording : MantiqColors.quiet,
                fontSize: 10,
              ),
            ),
          ],
        ),
        const SizedBox(height: MantiqSpace.md),
        Row(
          children: [
            _RecordButton(
              active: isRecording,
              saving: isSaving,
              onPressed: onToggle,
            ),
            const SizedBox(width: MantiqSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isSaving
                              ? 'حفظ التسجيل'
                              : isRecording
                                  ? 'أوقف التسجيل عند اكتمال العينة'
                                  : hasRecording
                                      ? 'تسجيل صوت جديد'
                                      : 'ابدأ تسجيل صوت من حولك',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MantiqColors.secondary,
                            fontSize: 11,
                            height: 1.5,
                          ),
                        ),
                      ),
                      if (isRecording || hasRecording)
                        Text(
                          _formatDuration(duration),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            color: MantiqColors.ink,
                            fontSize: 13,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SignalLevelMeter(
                    dbfs: isRecording ? liveDbfs : null,
                    enabled: isRecording,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.active,
    required this.saving,
    required this.onPressed,
  });

  final bool active;
  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = active ? MantiqColors.recording : MantiqColors.signal;
    return Semantics(
      button: true,
      label: saving
          ? 'جارٍ حفظ التسجيل'
          : active
              ? 'إيقاف التسجيل'
              : 'بدء تسجيل صوت',
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          key: const Key('record-control'),
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: MantiqMotion.transition,
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: active ? 0.12 : 0.07),
              border: Border.all(
                color: color.withValues(alpha: active ? 0.78 : 0.52),
                width: 1.2,
              ),
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: MantiqMotion.feedback,
                child: saving
                    ? SizedBox(
                        key: const ValueKey('saving-indicator'),
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.6,
                          color: color,
                        ),
                      )
                    : Icon(
                        active ? Icons.stop_rounded : Icons.mic_none_rounded,
                        key: ValueKey(active),
                        size: active ? 22 : 23,
                        color: color,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignalLevelMeter extends StatelessWidget {
  const _SignalLevelMeter({required this.dbfs, required this.enabled});

  final double? dbfs;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final level =
        dbfs == null ? 0.0 : ((dbfs! + 60) / 60).clamp(0.0, 1.0).toDouble();
    final litBars = (level * 18).round();
    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(18, (index) {
              final lit = enabled && index < litBars;
              final color =
                  index >= 15 ? MantiqColors.recording : MantiqColors.signal;
              return Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsetsDirectional.only(end: 2),
                  decoration: BoxDecoration(
                    color: lit
                        ? color.withValues(alpha: 0.9)
                        : MantiqColors.rule.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(MantiqCorners.hairline),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 7),
        SizedBox(
          width: 52,
          child: Text(
            enabled && dbfs != null
                ? '${dbfs!.toStringAsFixed(0)} dBFS'
                : '— dBFS',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: MantiqColors.quiet,
              fontSize: 9,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class AnalysisSummary extends StatelessWidget {
  const AnalysisSummary({
    super.key,
    required this.spectrum,
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.onTogglePlayback,
    required this.onSeek,
    required this.onSeekEnd,
  });

  final AudioSpectrum spectrum;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final VoidCallback onTogglePlayback;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onSeekEnd;

  @override
  Widget build(BuildContext context) {
    final totalMs = duration.inMilliseconds.clamp(1, 1 << 31);
    final positionMs = position.inMilliseconds.clamp(0, totalMs).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 22, color: MantiqColors.rule),
        Row(
          children: [
            Expanded(
              child: _Measurement(
                label: 'قمة التردد',
                value: spectrum.peakFrequencyHz == null
                    ? '—'
                    : '${spectrum.peakFrequencyHz!.round()} Hz',
              ),
            ),
            const _MeasurementRule(),
            Expanded(
              child: _Measurement(
                label: 'ذروة الإشارة',
                value: spectrum.peakLevelDbfs == null
                    ? '—'
                    : '${spectrum.peakLevelDbfs!.toStringAsFixed(1)} dBFS',
              ),
            ),
            const _MeasurementRule(),
            Expanded(
              child: _Measurement(
                label: 'RMS',
                value: spectrum.rmsDbfs == null
                    ? '—'
                    : '${spectrum.rmsDbfs!.toStringAsFixed(1)} dBFS',
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            IconButton(
              key: const Key('play-recording'),
              onPressed: onTogglePlayback,
              tooltip: isPlaying ? 'إيقاف التشغيل' : 'تشغيل التسجيل',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              icon: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: MantiqColors.signal,
                size: 22,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              _formatDuration(position),
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: MantiqColors.quiet,
                fontSize: 9,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Expanded(
              child: Slider(
                key: const Key('recording-seek'),
                value: positionMs,
                min: 0,
                max: totalMs.toDouble(),
                onChanged: onSeek,
                onChangeEnd: onSeekEnd,
              ),
            ),
            Text(
              _formatDuration(duration),
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                color: MantiqColors.quiet,
                fontSize: 9,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _Measurement extends StatelessWidget {
  const _Measurement({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: MantiqColors.quiet, fontSize: 9),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: MantiqColors.ink,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
}

class _MeasurementRule extends StatelessWidget {
  const _MeasurementRule();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: MantiqColors.rule,
      );
}
