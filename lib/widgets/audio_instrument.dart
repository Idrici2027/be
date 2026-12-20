import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design/tokens.dart';

class AudioInstrument extends StatefulWidget {
  const AudioInstrument({
    super.key,
    required this.frames,
    required this.hasSavedSample,
    required this.sampleRate,
    required this.duration,
    required this.isRecording,
    required this.isPlaying,
    required this.playbackPosition,
    required this.height,
    this.compact = false,
  });

  final List<List<double>> frames;
  final bool hasSavedSample;
  final int? sampleRate;
  final Duration? duration;
  final bool isRecording;
  final bool isPlaying;
  final Duration playbackPosition;
  final double height;
  final bool compact;

  bool get hasSpectrum => frames.isNotEmpty && frames.first.isNotEmpty;
  bool get hasSignal =>
      hasSpectrum && frames.any((frame) => frame.any((value) => value > 0));

  @override
  State<AudioInstrument> createState() => _AudioInstrumentState();
}

class _AudioInstrumentState extends State<AudioInstrument> {
  double _rotationX = -0.38;
  double _rotationY = 0.48;
  double _zoom = 1;
  double _previousGestureScale = 1;

  void _onScaleStart(ScaleStartDetails details) => _previousGestureScale = 1;

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      _rotationY += details.focalPointDelta.dx * 0.006;
      _rotationX = (_rotationX + details.focalPointDelta.dy * 0.006).clamp(
        -1.15,
        1.15,
      );
      if (details.pointerCount > 1) {
        final ratio = details.scale / _previousGestureScale;
        _zoom = (_zoom * ratio).clamp(0.76, 1.5);
        _previousGestureScale = details.scale;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final stateLabel = widget.isRecording
        ? 'تسجيل · تحليل الطيف بعد الحفظ'
        : widget.hasSignal
        ? 'تحليل WAV'
        : widget.hasSavedSample
        ? 'عينة محفوظة · لا إشارة'
        : 'بانتظار عينة';
    final sampleRate = widget.sampleRate;
    final maxFrequency = sampleRate == null ? null : sampleRate / 2;
    final progress =
        widget.duration == null || widget.duration!.inMicroseconds == 0
        ? 0.0
        : (widget.playbackPosition.inMicroseconds /
                  widget.duration!.inMicroseconds)
              .clamp(0.0, 1.0)
              .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact)
          Row(
            children: [
              const Text(
                '01',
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
                  'بصمة الطيف',
                  style: TextStyle(
                    color: MantiqColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                stateLabel,
                style: TextStyle(
                  color: widget.isRecording
                      ? MantiqColors.recording
                      : MantiqColors.quiet,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        if (!widget.compact) const SizedBox(height: MantiqSpace.sm),
        Container(
          height: widget.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: MantiqColors.plot,
            border: Border.symmetric(
              horizontal: BorderSide(
                color: MantiqColors.rule.withValues(alpha: 0.8),
              ),
            ),
          ),
          child: GestureDetector(
            key: const Key('spectrum-3d-view'),
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _InstrumentPainter(
                      frames: widget.hasSignal
                          ? widget.frames
                          : const <List<double>>[],
                      rotationX: _rotationX,
                      rotationY: _rotationY,
                      zoom: _zoom,
                      playbackProgress: progress,
                      showPlaybackCursor: widget.isPlaying && widget.hasSignal,
                    ),
                  ),
                ),
                Positioned(
                  top: 11,
                  right: 12,
                  child: _ChartLabel(
                    widget.compact
                        ? 'تردد · شدة · زمن'
                        : widget.hasSavedSample
                        ? 'X تردد · Y شدة نسبية · Z زمن'
                        : 'X · Y · Z',
                  ),
                ),
                Positioned(
                  top: 11,
                  left: 12,
                  child: _ChartLabel(
                    widget.compact
                        ? 'WAV'
                        : widget.hasSavedSample
                        ? 'WAV / PCM'
                        : 'معاينة المحاور',
                    color: widget.hasSavedSample
                        ? MantiqColors.signal
                        : MantiqColors.quiet,
                  ),
                ),
                if (!widget.hasSignal)
                  Positioned.fill(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.isRecording
                                  ? Icons.multitrack_audio_rounded
                                  : Icons.graphic_eq_rounded,
                              size: 21,
                              color: widget.isRecording
                                  ? MantiqColors.signal
                                  : MantiqColors.quiet,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.isRecording
                                  ? 'سيظهر الطيف بعد حفظ العينة'
                                  : widget.hasSavedSample
                                  ? 'عينة WAV محفوظة · لا توجد إشارة فوق مستوى الصمت'
                                  : 'شبكة معاينة فقط · لا توجد بيانات صوتية بعد',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: MantiqColors.secondary,
                                fontSize: 11,
                                height: 1.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 10,
                  right: 12,
                  child: _ChartLabel(
                    widget.compact
                        ? 'Hz'
                        : maxFrequency == null
                        ? 'التردد · Hz'
                        : '0 — ${(maxFrequency / 1000).toStringAsFixed(1)} kHz',
                  ),
                ),
                Positioned(
                  bottom: 10,
                  left: 12,
                  child: _ChartLabel(
                    widget.compact
                        ? 'طيف'
                        : widget.hasSignal
                        ? 'السعة النسبية'
                        : 'شدة',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!widget.compact) ...[
          const SizedBox(height: 7),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'اسحب لتدوير المشهد · إصبعان للتكبير',
                  style: TextStyle(color: MantiqColors.quiet, fontSize: 10),
                ),
              ),
              if (widget.hasSavedSample && widget.duration != null)
                Text(
                  'زمن العينة ${_formatDuration(widget.duration!)}',
                  style: const TextStyle(
                    color: MantiqColors.secondary,
                    fontSize: 10,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _ChartLabel extends StatelessWidget {
  const _ChartLabel(this.text, {this.color = MantiqColors.secondary});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: color,
      fontSize: 9,
      height: 1.2,
      fontWeight: FontWeight.w500,
    ),
  );
}

class _InstrumentPainter extends CustomPainter {
  const _InstrumentPainter({
    required this.frames,
    required this.rotationX,
    required this.rotationY,
    required this.zoom,
    required this.playbackProgress,
    required this.showPlaybackCursor,
  });

  final List<List<double>> frames;
  final double rotationX;
  final double rotationY;
  final double zoom;
  final double playbackProgress;
  final bool showPlaybackCursor;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * 0.51, size.height * 0.61);
    final unit =
        math.min(size.width * 0.40, size.height * 0.71).toDouble() * zoom;
    final gridPaint = Paint()
      ..color = MantiqColors.secondary.withValues(alpha: 0.10)
      ..strokeWidth = 0.65;
    final xAxisPaint = Paint()
      ..color = MantiqColors.secondary.withValues(alpha: 0.42)
      ..strokeWidth = 0.9;
    final yAxisPaint = Paint()
      ..color = MantiqColors.signal.withValues(alpha: 0.55)
      ..strokeWidth = 1.1;
    final zAxisPaint = Paint()
      ..color = MantiqColors.peak.withValues(alpha: 0.42)
      ..strokeWidth = 0.9;

    for (var step = 0; step <= 4; step++) {
      final gridValue = -1 + step * 0.5;
      _line3d(
        canvas,
        origin,
        unit,
        _Point3(gridValue, 0, -0.82),
        _Point3(gridValue, 0, 0.82),
        gridPaint,
      );
      _line3d(
        canvas,
        origin,
        unit,
        _Point3(-1, 0, gridValue * 0.82),
        _Point3(1, 0, gridValue * 0.82),
        gridPaint,
      );
    }
    for (var step = 1; step <= 3; step++) {
      final level = step * 0.25;
      _line3d(
        canvas,
        origin,
        unit,
        _Point3(-1, level, -0.82),
        _Point3(-1, level, 0.82),
        gridPaint,
      );
    }
    _line3d(
      canvas,
      origin,
      unit,
      const _Point3(-1.08, 0, 0),
      const _Point3(1.08, 0, 0),
      xAxisPaint,
    );
    _line3d(
      canvas,
      origin,
      unit,
      const _Point3(-1, 0, -0.82),
      const _Point3(-1, 1.08, -0.82),
      yAxisPaint,
    );
    _line3d(
      canvas,
      origin,
      unit,
      const _Point3(-1, 0, -0.9),
      const _Point3(-1, 0, 0.9),
      zAxisPaint,
    );

    if (frames.isEmpty || frames.first.isEmpty) return;
    final frameCount = frames.length;
    final binCount = frames.first.length;

    // One restrained line per measured time slice; height is the real spectrum
    // normalized only for legible comparison within this one recording.
    for (var time = 0; time < frameCount; time++) {
      final frame = frames[time];
      final z = frameCount == 1 ? 0.0 : -0.78 + 1.56 * time / (frameCount - 1);
      final recency = frameCount == 1
          ? 1.0
          : 0.54 + 0.36 * time / (frameCount - 1);
      for (var bin = 1; bin < binCount; bin++) {
        final previousX = -1 + 2 * (bin - 1) / (binCount - 1);
        final x = -1 + 2 * bin / (binCount - 1);
        final previous = _project(
          origin,
          unit,
          _Point3(previousX, frame[bin - 1] * 0.96, z),
        );
        final point = _project(origin, unit, _Point3(x, frame[bin] * 0.96, z));
        final intensity = (frame[bin - 1] + frame[bin]) / 2;
        canvas.drawLine(
          previous,
          point,
          Paint()
            ..color = _spectrumColor(intensity).withValues(alpha: recency)
            ..strokeWidth = time == frameCount - 1 ? 1.45 : 0.9
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // A few measured temporal contours make depth legible without visual noise.
    final timeStep = math.max(1, binCount ~/ 10).toInt();
    for (var bin = 0; bin < binCount; bin += timeStep) {
      final path = Path();
      for (var time = 0; time < frameCount; time++) {
        final z = frameCount == 1
            ? 0.0
            : -0.78 + 1.56 * time / (frameCount - 1);
        final point = _project(
          origin,
          unit,
          _Point3(-1 + 2 * bin / (binCount - 1), frames[time][bin] * 0.96, z),
        );
        if (time == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = MantiqColors.signal.withValues(alpha: 0.17)
          ..strokeWidth = 0.65
          ..style = PaintingStyle.stroke,
      );
    }

    if (showPlaybackCursor && frameCount > 1) {
      final frameIndex = (playbackProgress * (frameCount - 1)).round().clamp(
        0,
        frameCount - 1,
      );
      final z = -0.78 + 1.56 * frameIndex / (frameCount - 1);
      _line3d(
        canvas,
        origin,
        unit,
        _Point3(-1, 0.02, z),
        _Point3(1, 0.02, z),
        Paint()
          ..color = MantiqColors.peak.withValues(alpha: 0.92)
          ..strokeWidth = 1.25,
      );
    }
  }

  Offset _project(Offset origin, double unit, _Point3 point) {
    final cosX = math.cos(rotationX);
    final sinX = math.sin(rotationX);
    final y1 = point.y * cosX - point.z * sinX;
    final z1 = point.y * sinX + point.z * cosX;
    final cosY = math.cos(rotationY);
    final sinY = math.sin(rotationY);
    final x2 = point.x * cosY + z1 * sinY;
    final z2 = -point.x * sinY + z1 * cosY;
    final perspective = 3.25 / (3.65 + z2);
    return Offset(
      origin.dx + x2 * unit * perspective,
      origin.dy - y1 * unit * perspective,
    );
  }

  Color _spectrumColor(double intensity) {
    const colors = [
      Color(0xFF2452C8),
      Color(0xFF12A9D2),
      Color(0xFF35C78A),
      Color(0xFFE7D44A),
      Color(0xFFFF783D),
    ];
    final position = intensity.clamp(0.0, 1.0) * (colors.length - 1);
    final segment = position.floor().clamp(0, colors.length - 2).toInt();
    return Color.lerp(
      colors[segment],
      colors[segment + 1],
      position - segment,
    )!;
  }

  void _line3d(
    Canvas canvas,
    Offset origin,
    double unit,
    _Point3 first,
    _Point3 second,
    Paint paint,
  ) {
    canvas.drawLine(
      _project(origin, unit, first),
      _project(origin, unit, second),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _InstrumentPainter oldDelegate) =>
      !identical(frames, oldDelegate.frames) ||
      rotationX != oldDelegate.rotationX ||
      rotationY != oldDelegate.rotationY ||
      zoom != oldDelegate.zoom ||
      playbackProgress != oldDelegate.playbackProgress ||
      showPlaybackCursor != oldDelegate.showPlaybackCursor;
}

class _Point3 {
  const _Point3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}
