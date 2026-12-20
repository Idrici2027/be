import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../audio_analysis.dart';
import '../design/tokens.dart';
import '../models/bird_recording.dart';
import '../services/bird_library_store.dart';
import '../widgets/audio_instrument.dart';
import '../widgets/bird_photo_cover.dart';

class BirdRecordingDetailScreen extends StatefulWidget {
  const BirdRecordingDetailScreen({
    super.key,
    required this.recording,
    this.store,
    this.spectrumFuture,
  });

  final BirdRecording recording;
  final BirdLibraryStore? store;
  final Future<AudioSpectrum>? spectrumFuture;

  @override
  State<BirdRecordingDetailScreen> createState() =>
      _BirdRecordingDetailScreenState();
}

class _BirdRecordingDetailScreenState extends State<BirdRecordingDetailScreen> {
  final AudioPlayer _player = AudioPlayer();
  final ImagePicker _imagePicker = ImagePicker();
  late final Future<AudioSpectrum> _analysisFuture =
      widget.spectrumFuture ?? _analyse();
  late BirdRecording _recording;
  StreamSubscription<void>? _completeSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  bool _isPlaying = false;
  bool _updatingPhoto = false;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _recording = widget.recording;
    _completeSubscription = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _position = Duration.zero;
      });
    });
    _positionSubscription = _player.onPositionChanged.listen((position) {
      if (mounted) setState(() => _position = position);
    });
  }

  Future<AudioSpectrum> _analyse() async {
    final file = File(widget.recording.audioPath);
    if (!await file.exists()) {
      throw const FileSystemException('ملف WAV غير موجود.');
    }
    return WavSpectrumAnalyzer.analyze(await file.readAsBytes());
  }

  Future<void> _changePhoto() async {
    final store = widget.store;
    if (store == null || _updatingPhoto) return;
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1800,
      );
      if (image == null || !mounted) return;
      setState(() => _updatingPhoto = true);
      final updated = await store.updateImage(
        id: _recording.id,
        imageSourcePath: image.path,
      );
      if (!mounted) return;
      setState(() => _recording = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ صورة الطائر على هذا الجهاز.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذّر إضافة الصورة؛ حاول اختيار صورة أخرى.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _togglePlayback() async {
    try {
      if (_isPlaying) {
        await _player.pause();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        await _player.play(DeviceFileSource(widget.recording.audioPath));
        if (mounted) setState(() => _isPlaying = true);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر تشغيل ملف التسجيل.')));
    }
  }

  @override
  void dispose() {
    unawaited(_completeSubscription?.cancel());
    unawaited(_positionSubscription?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بيانات التسجيل')),
      body: FutureBuilder<AudioSpectrum>(
        future: _analysisFuture,
        builder: (context, snapshot) => SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(MantiqCorners.subtle),
                child: BirdPhotoCover(
                  imagePath: _recording.imagePath,
                  title: _recording.birdName,
                  height: 190,
                ),
              ),
              if (widget.store != null) ...[
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  key: const Key('add-bird-photo'),
                  onPressed: _updatingPhoto ? null : _changePhoto,
                  icon: _updatingPhoto
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _recording.imagePath == null
                              ? Icons.add_photo_alternate_outlined
                              : Icons.photo_camera_back_outlined,
                        ),
                  label: Text(
                    _updatingPhoto
                        ? 'جارٍ حفظ الصورة…'
                        : _recording.imagePath == null
                        ? 'إضافة صورة للطائر'
                        : 'تغيير صورة الطائر',
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (snapshot.connectionState != ConnectionState.done)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snapshot.hasError || !snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'تعذّر قراءة تحليل هذا الملف. لا تُعرض قياسات بديلة أو تقديرية.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: MantiqColors.secondary,
                      height: 1.6,
                    ),
                  ),
                )
              else ...[
                _buildSpectrum(snapshot.data!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpectrum(AudioSpectrum spectrum) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AudioInstrument(
        frames: spectrum.hasSignal ? spectrum.frames : const <List<double>>[],
        hasSavedSample: true,
        sampleRate: spectrum.sampleRate,
        duration: spectrum.duration,
        isRecording: false,
        isPlaying: _isPlaying,
        playbackPosition: _position,
        height: 228,
      ),
      const SizedBox(height: 12),
      _MeasuredValues(spectrum: spectrum),
      const SizedBox(height: 6),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.tonalIcon(
          onPressed: _togglePlayback,
          icon: Icon(
            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          ),
          label: Text(_isPlaying ? 'إيقاف مؤقت' : 'تشغيل التسجيل'),
        ),
      ),
      const SizedBox(height: 10),
      const Text(
        'الاسم والصورة أضافهما المستخدم. هذه قياسات للتسجيل وليست تعرّفاً آلياً على نوع الطائر.',
        style: TextStyle(color: MantiqColors.quiet, fontSize: 10, height: 1.55),
      ),
    ],
  );
}

class _MeasuredValues extends StatelessWidget {
  const _MeasuredValues({required this.spectrum});

  final AudioSpectrum spectrum;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: MantiqColors.rule),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: _Metric(
              label: 'قمة التردد',
              value: spectrum.peakFrequencyHz == null
                  ? 'غير متاح'
                  : '${spectrum.peakFrequencyHz!.round()} Hz',
            ),
          ),
          Expanded(
            child: _Metric(
              label: 'RMS',
              value: spectrum.rmsDbfs == null
                  ? 'غير متاح'
                  : '${spectrum.rmsDbfs!.toStringAsFixed(1)} dBFS',
            ),
          ),
          Expanded(
            child: _Metric(label: 'المدة', value: _duration(spectrum.duration)),
          ),
        ],
      ),
    );
  }

  String _duration(Duration duration) =>
      '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(color: MantiqColors.quiet, fontSize: 9),
      ),
      const SizedBox(height: 5),
      Text(
        value,
        textDirection: TextDirection.ltr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: MantiqColors.ink,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}
