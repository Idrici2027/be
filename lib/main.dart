import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'audio_analysis.dart';

void main() => runApp(const MantiqAlTayrApp());

const _background = Color(0xFF061018);
const _panel = Color(0xFF0A1B25);
const _teal = Color(0xFF45E4D0);
const _sky = Color(0xFF65BFFF);
const _muted = Color(0xFF9BB4BE);

class MantiqAlTayrApp extends StatelessWidget {
  const MantiqAlTayrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'منطق الطير',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _teal,
          brightness: Brightness.dark,
          surface: _panel,
        ),
        fontFamily: 'sans-serif',
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: MantiqHomePage(),
      ),
    );
  }
}

class MantiqHomePage extends StatefulWidget {
  const MantiqHomePage({super.key});

  @override
  State<MantiqHomePage> createState() => _MantiqHomePageState();
}

class _MantiqHomePageState extends State<MantiqHomePage> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<void>? _playerCompleteSubscription;
  Timer? _durationTimer;

  bool _isRecording = false;
  bool _isPlaying = false;
  bool _recorderUsed = false;
  bool _playerUsed = false;
  Duration _elapsed = Duration.zero;
  String? _recordingPath;
  String? _analysisMessage;
  AudioSpectrum? _spectrum;
  double _rotationX = -0.42;
  double _rotationY = 0.56;
  double _zoom = 1;
  double _previousGestureScale = 1;

  @override
  void initState() {
    super.initState();
    _playerCompleteSubscription = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isPlaying = false);
    });
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _playerCompleteSubscription?.cancel();
    if (_recorderUsed) unawaited(_recorder.dispose());
    if (_playerUsed) unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      _recorderUsed = true;
      final allowed = await _recorder.hasPermission();
      if (!allowed) {
        _showMessage('يرجى السماح باستخدام الميكروفون لبدء التسجيل.');
        return;
      }
      final directory = await getTemporaryDirectory();
      final path =
          '${directory.path}/mantiq_${DateTime.now().millisecondsSinceEpoch}.wav';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 22050,
          numChannels: 1,
        ),
        path: path,
      );
      if (!mounted) return;
      setState(() {
        _recordingPath = path;
        _spectrum = null;
        _analysisMessage = null;
        _elapsed = Duration.zero;
        _isRecording = true;
        _isPlaying = false;
      });
      _durationTimer?.cancel();
      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_isRecording) return;
        if (_elapsed >= const Duration(minutes: 1)) {
          unawaited(_stopRecording(limitReached: true));
          return;
        }
        setState(() => _elapsed += const Duration(seconds: 1));
      });
    } catch (_) {
      _showMessage('تعذّر بدء التسجيل. تحقق من صلاحية الميكروفون.');
    }
  }

  Future<void> _stopRecording({bool limitReached = false}) async {
    if (!_isRecording) return;
    _durationTimer?.cancel();
    setState(() => _isRecording = false);
    try {
      final stoppedPath = await _recorder.stop();
      final path = stoppedPath ?? _recordingPath;
      if (path == null || !await File(path).exists()) {
        setState(() => _analysisMessage = 'لم يُحفظ ملف التسجيل.');
        return;
      }
      final bytes = await File(path).readAsBytes();
      final result = WavSpectrumAnalyzer.analyze(bytes);
      if (!mounted) return;
      setState(() {
        _recordingPath = path;
        _spectrum = result;
        _analysisMessage = 'تم تحليل بيانات التسجيل المحفوظ على الجهاز.';
      });
      if (limitReached)
        _showMessage('اكتمل التسجيل عند بلوغ الحد الوقائي البالغ دقيقة واحدة.');
    } on FormatException catch (error) {
      if (mounted) setState(() => _analysisMessage = error.message);
    } catch (error) {
      if (mounted)
        setState(() => _analysisMessage =
            'تعذّر تحليل التسجيل. يمكنك تشغيل الملف المحفوظ.');
    }
  }

  Future<void> _togglePlayback() async {
    final path = _recordingPath;
    if (path == null || !await File(path).exists()) {
      _showMessage('سجّل صوتًا أولًا؛ لا يوجد تسجيل محفوظ للتشغيل.');
      return;
    }
    try {
      if (_isPlaying) {
        await _player.stop();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        await _player.play(DeviceFileSource(path));
        if (mounted) setState(() => _isPlaying = true);
      }
    } catch (error) {
      _showMessage('تعذّر تشغيل ملف التسجيل على هذا الجهاز.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showGeneratorUnavailable() {
    _showMessage(
        'محرك توليد أصوات الطيور غير متاح حاليًا؛ لم يتم إنشاء أي صوت.');
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _onScaleStart(ScaleStartDetails details) => _previousGestureScale = 1;

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      _rotationY += details.focalPointDelta.dx * 0.008;
      _rotationX =
          (_rotationX + details.focalPointDelta.dy * 0.008).clamp(-1.25, 1.25);
      if (details.pointerCount > 1) {
        final ratio = details.scale / _previousGestureScale;
        _zoom = (_zoom * ratio).clamp(0.68, 1.65);
        _previousGestureScale = details.scale;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [_background, Color(0xFF081923), Color(0xFF061018)],
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopBar(),
                const SizedBox(height: 26),
                _buildVerse(),
                const SizedBox(height: 25),
                _buildControlCards(),
                if (_analysisMessage != null) ...[
                  const SizedBox(height: 12),
                  _buildAnalysisStatus(),
                ],
                const SizedBox(height: 28),
                _buildVisualizationHeader(),
                const SizedBox(height: 12),
                _buildVisualization(),
                const SizedBox(height: 15),
                _buildFootnote(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _teal.withValues(alpha: 0.32)),
            color: _teal.withValues(alpha: 0.08),
          ),
          child: const Icon(Icons.graphic_eq_rounded, color: _teal, size: 24),
        ),
        const SizedBox(width: 11),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('منطق الطير',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2)),
              SizedBox(height: 2),
              Text('مختبر الصوتيات',
                  style: TextStyle(
                      fontSize: 11, color: _muted, letterSpacing: 1.2)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: const Color(0xFF0B2730),
            border: Border.all(color: _teal.withValues(alpha: 0.15)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 13, color: _teal),
              SizedBox(width: 5),
              Text('محلي', style: TextStyle(fontSize: 11, color: _teal)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVerse() {
    return Column(
      children: [
        Text(
          '﴿وَعُلِّمْنَا مَنطِقَ الطَّيْرِ﴾',
          key: const Key('quran-verse'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFE5FAF6),
            fontSize: 27,
            height: 1.75,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(color: Color(0x663DE3CE), blurRadius: 18)],
          ),
        ),
        const SizedBox(height: 4),
        Container(
            width: 42,
            height: 2,
            decoration: BoxDecoration(
                color: _teal, borderRadius: BorderRadius.circular(3))),
        const SizedBox(height: 10),
        const Text(
          'استكشف الصوت، وتعرّف على طيفه',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildControlCards() {
    return Row(
      children: [
        Expanded(
          child: _ActionCard(
            key: const Key('record-control'),
            icon: _isRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
            title: _isRecording ? 'إيقاف التسجيل' : 'تسجيل صوت الطير',
            subtitle: _isRecording
                ? 'جارٍ التسجيل · ${_formatDuration(_elapsed)}'
                : 'WAV · ميكروفون الجهاز',
            accent: _isRecording ? const Color(0xFFFF7184) : _teal,
            active: _isRecording,
            onTap: _toggleRecording,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: _ActionCard(
            key: const Key('generate-control'),
            icon: Icons.waves_rounded,
            title: 'توليد صوت الطير',
            subtitle: 'محرك التوليد غير متاح',
            accent: _sky,
            onTap: _showGeneratorUnavailable,
          ),
        ),
      ],
    );
  }

  Widget _buildAnalysisStatus() {
    final canPlay = _recordingPath != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          Icon(
              _spectrum == null
                  ? Icons.info_outline_rounded
                  : Icons.insights_rounded,
              size: 18,
              color: _spectrum == null ? _muted : _teal),
          const SizedBox(width: 9),
          Expanded(
              child: Text(_analysisMessage!,
                  style: const TextStyle(
                      color: _muted, fontSize: 11, height: 1.45))),
          if (canPlay) ...[
            const SizedBox(width: 8),
            IconButton(
              key: const Key('play-recording'),
              onPressed: _togglePlayback,
              visualDensity: VisualDensity.compact,
              tooltip: _isPlaying ? 'إيقاف التشغيل' : 'تشغيل التسجيل',
              icon: Icon(
                  _isPlaying
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_outline_rounded,
                  color: _teal,
                  size: 24),
            ),
            Text(_formatDuration(_spectrum?.duration ?? _elapsed),
                style: const TextStyle(
                    color: _teal,
                    fontSize: 11,
                    fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ],
      ),
    );
  }

  Widget _buildVisualizationHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('التصوّر الطيفي ثلاثي الأبعاد',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFE5F4F7))),
              SizedBox(height: 4),
              Text('تردد · شدة · زمن',
                  style: TextStyle(fontSize: 11, color: _muted)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
              color: _teal.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(7)),
          child: const Text('3D',
              style: TextStyle(
                  color: _teal,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1)),
        ),
      ],
    );
  }

  Widget _buildVisualization() {
    final frames = _spectrum?.frames ?? const <List<double>>[];
    return Container(
      height: 310,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _teal.withValues(alpha: 0.19)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A1E29), Color(0xFF07131D), Color(0xFF091923)],
        ),
        boxShadow: [
          BoxShadow(
              color: _teal.withValues(alpha: 0.05),
              blurRadius: 22,
              spreadRadius: 1)
        ],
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
                painter: Spectrum3DPainter(
                  frames: frames,
                  rotationX: _rotationX,
                  rotationY: _rotationY,
                  zoom: _zoom,
                ),
              ),
            ),
            Positioned(
              top: 14,
              right: 14,
              child: _ChartBadge(
                  text: _spectrum == null
                      ? 'X · Y · Z'
                      : '${frames.length} × ${_spectrum!.binCount} عينة طيفية'),
            ),
            if (_spectrum == null)
              const Positioned.fill(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.only(top: 32),
                    child: Text('سجّل مقطعًا لعرض بياناته الصوتية هنا',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(color: Color(0xFF78939F), fontSize: 12)),
                  ),
                ),
              ),
            Positioned(
              bottom: 12,
              left: 13,
              child: Row(
                children: [
                  Icon(Icons.touch_app_rounded,
                      size: 14, color: _sky.withValues(alpha: 0.8)),
                  const SizedBox(width: 5),
                  const Text('اسحب للتدوير · كبّر بإصبعين',
                      style: TextStyle(color: Color(0xFF78939F), fontSize: 10)),
                ],
              ),
            ),
            if (_spectrum != null)
              Positioned(
                bottom: 12,
                right: 13,
                child: Text(
                    '0–${(_spectrum!.maximumFrequency / 1000).toStringAsFixed(1)} kHz',
                    style: const TextStyle(color: _teal, fontSize: 10)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFootnote() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, size: 15, color: Color(0xFF66808A)),
        SizedBox(width: 7),
        Expanded(
          child: Text(
            'يبقى التسجيل على الجهاز. التحليل يعرض طيف التردد من الملف المسجّل؛ ولا يفسّر لغة الطيور أو يولّد أصواتًا.',
            style:
                TextStyle(color: Color(0xFF78939F), fontSize: 10, height: 1.6),
          ),
        ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? const Color(0xFF291924) : _panel,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 116),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: accent.withValues(alpha: active ? 0.45 : 0.16)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(height: 12),
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFE5F4F7))),
              const SizedBox(height: 4),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10,
                      color: active ? const Color(0xFFFFA6B0) : _muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartBadge extends StatelessWidget {
  const _ChartBadge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
            color: const Color(0xDD07151E),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08))),
        child: Text(text,
            style: const TextStyle(
                color: Color(0xFFB4CDD5), fontSize: 9, letterSpacing: 0.2)),
      );
}

class Spectrum3DPainter extends CustomPainter {
  const Spectrum3DPainter({
    required this.frames,
    required this.rotationX,
    required this.rotationY,
    required this.zoom,
  });

  final List<List<double>> frames;
  final double rotationX;
  final double rotationY;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * 0.51, size.height * 0.61);
    final unit = math.min(size.width * 0.43, size.height * 0.72) * zoom;
    final gridPaint = Paint()
      ..color = const Color(0xFF54B5C4).withValues(alpha: 0.12)
      ..strokeWidth = 0.7;
    final axisX = Paint()
      ..color = _sky.withValues(alpha: 0.82)
      ..strokeWidth = 1.3;
    final axisY = Paint()
      ..color = _teal.withValues(alpha: 0.9)
      ..strokeWidth = 1.3;
    final axisZ = Paint()
      ..color = const Color(0xFFB19BFF).withValues(alpha: 0.76)
      ..strokeWidth = 1.3;

    for (var index = 0; index <= 8; index++) {
      final value = -1 + index / 4;
      _line3d(canvas, origin, unit, _Point3(value, 0, -1), _Point3(value, 0, 1),
          gridPaint);
      _line3d(canvas, origin, unit, _Point3(-1, 0, value), _Point3(1, 0, value),
          gridPaint);
    }
    _line3d(canvas, origin, unit, const _Point3(-1.12, 0, 0),
        const _Point3(1.12, 0, 0), axisX);
    _line3d(canvas, origin, unit, const _Point3(-1, 0, 0),
        const _Point3(-1, 1.3, 0), axisY);
    _line3d(canvas, origin, unit, const _Point3(-1, 0, -1.1),
        const _Point3(-1, 0, 1.1), axisZ);

    if (frames.isEmpty || frames.first.isEmpty) return;
    final frameCount = frames.length;
    final bins = frames.first.length;

    // Frequency curves, one per sampled moment in the recording.
    for (var time = 0; time < frameCount; time++) {
      final frame = frames[time];
      final z = frameCount == 1 ? 0.0 : -0.88 + 1.76 * time / (frameCount - 1);
      for (var bin = 0; bin < bins - 1; bin++) {
        final x1 = -1 + 2 * bin / (bins - 1);
        final x2 = -1 + 2 * (bin + 1) / (bins - 1);
        final level = (frame[bin] + frame[bin + 1]) / 2;
        final paint = Paint()
          ..color =
              Color.lerp(const Color(0xFF188F9C), _teal, level.clamp(0.0, 1.0))!
                  .withValues(alpha: 0.35 + level * 0.62)
          ..strokeWidth = 0.75 + level * 0.8
          ..strokeCap = StrokeCap.round;
        _line3d(canvas, origin, unit, _Point3(x1, frame[bin] * 1.1, z),
            _Point3(x2, frame[bin + 1] * 1.1, z), paint);
      }
      if (time % 3 == 0) {
        for (var bin = 2; bin < bins; bin += 5) {
          final value = frame[bin];
          final point = _project(
              origin, unit, _Point3(-1 + 2 * bin / (bins - 1), value * 1.1, z));
          canvas.drawCircle(point, 1.2 + value * 1.6,
              Paint()..color = _teal.withValues(alpha: 0.22 + value * 0.72));
        }
      }
    }

    // Time curves connect the same frequency across the depth of the scene.
    for (var bin = 0; bin < bins; bin += 4) {
      final x = -1 + 2 * bin / (bins - 1);
      final path = Path();
      for (var time = 0; time < frameCount; time++) {
        final z =
            frameCount == 1 ? 0.0 : -0.88 + 1.76 * time / (frameCount - 1);
        final value = frames[time][bin];
        final position = _project(origin, unit, _Point3(x, value * 1.1, z));
        if (time == 0) {
          path.moveTo(position.dx, position.dy);
        } else {
          path.lineTo(position.dx, position.dy);
        }
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = _sky.withValues(alpha: 0.16)
            ..strokeWidth = 0.7
            ..style = PaintingStyle.stroke);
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
    final perspective = 3.4 / (3.7 + z2);
    return Offset(origin.dx + x2 * unit * perspective,
        origin.dy - y1 * unit * perspective);
  }

  void _line3d(Canvas canvas, Offset origin, double unit, _Point3 first,
      _Point3 second, Paint paint) {
    canvas.drawLine(
        _project(origin, unit, first), _project(origin, unit, second), paint);
  }

  @override
  bool shouldRepaint(covariant Spectrum3DPainter oldDelegate) =>
      !identical(frames, oldDelegate.frames) ||
      rotationX != oldDelegate.rotationX ||
      rotationY != oldDelegate.rotationY ||
      zoom != oldDelegate.zoom;
}

class _Point3 {
  const _Point3(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}
