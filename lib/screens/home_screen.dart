import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../audio_analysis.dart';
import '../design/tokens.dart';
import '../widgets/audio_instrument.dart';
import '../widgets/bird_recording_form_dialog.dart';
import '../widgets/brand_header.dart';
import '../widgets/generation_notice.dart';
import '../widgets/hero_section.dart';
import '../widgets/recording_controls.dart';
import '../services/bird_library_store.dart';
import 'bird_library_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  Timer? _durationTimer;
  StreamSubscription<Amplitude>? _amplitudeSubscription;
  bool _isRecording = false;
  bool _isSaving = false;
  bool _isPlaying = false;
  bool _playbackStarted = false;
  bool _hasSavedRecording = false;
  Duration _elapsed = Duration.zero;
  Duration _recordedDuration = Duration.zero;
  Duration _playbackPosition = Duration.zero;
  double? _liveDbfs;
  String? _recordingPath;
  String? _analysisMessage;
  AudioSpectrum? _spectrum;

  @override
  void initState() {
    super.initState();
    _subscriptions.add(_player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _playbackStarted = false;
        _playbackPosition = Duration.zero;
      });
    }));
    _subscriptions.add(_player.onPositionChanged.listen((position) {
      if (!mounted) return;
      setState(() => _playbackPosition = position);
    }));
    _subscriptions.add(_player.onDurationChanged.listen((duration) {
      if (!mounted || _spectrum != null) return;
      setState(() => _recordedDuration = duration);
    }));
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    unawaited(_amplitudeSubscription?.cancel());
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_recorder.dispose());
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _openLibrary() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const BirdLibraryScreen()),
    );
  }

  Future<void> _toggleRecording() async {
    if (_isSaving) return;
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      if (_playbackStarted || _isPlaying) {
        await _player.stop();
        _playbackStarted = false;
        if (mounted) {
          setState(() {
            _isPlaying = false;
            _playbackPosition = Duration.zero;
          });
        }
      }
      final allowed = await _recorder.hasPermission();
      if (!allowed) {
        _showMessage('يرجى السماح باستخدام الميكروفون لبدء التسجيل.');
        return;
      }
      final directory = await getApplicationDocumentsDirectory();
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
        _hasSavedRecording = false;
        _spectrum = null;
        _analysisMessage = null;
        _elapsed = Duration.zero;
        _recordedDuration = Duration.zero;
        _playbackPosition = Duration.zero;
        _playbackStarted = false;
        _isPlaying = false;
        _liveDbfs = null;
        _isRecording = true;
      });
      _amplitudeSubscription?.cancel();
      _amplitudeSubscription = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 180))
          .listen((amplitude) {
        if (!mounted || !_isRecording) return;
        setState(() => _liveDbfs = amplitude.current);
      });
      _durationTimer?.cancel();
      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_isRecording) return;
        final nextElapsed = _elapsed + const Duration(seconds: 1);
        if (nextElapsed >= const Duration(minutes: 1)) {
          setState(() => _elapsed = const Duration(minutes: 1));
          unawaited(_stopRecording(limitReached: true));
          return;
        }
        setState(() => _elapsed = nextElapsed);
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isRecording = false);
        _showMessage('تعذّر بدء التسجيل. تحقق من صلاحية الميكروفون.');
      }
    }
  }

  Future<void> _stopRecording({bool limitReached = false}) async {
    if (!_isRecording || _isSaving) return;
    _durationTimer?.cancel();
    await _amplitudeSubscription?.cancel();
    if (mounted) {
      setState(() {
        _isRecording = false;
        _isSaving = true;
        _liveDbfs = null;
      });
    }

    try {
      final stoppedPath = await _recorder.stop();
      final path = stoppedPath ?? _recordingPath;
      if (path == null || !await File(path).exists()) {
        if (mounted) {
          setState(() {
            _analysisMessage = 'لم يُحفظ ملف التسجيل.';
            _isSaving = false;
          });
        }
        return;
      }
      final file = File(path);
      final size = await file.length();
      if (size == 0) {
        throw const FormatException('ملف التسجيل فارغ.');
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _recordingPath = path;
        _hasSavedRecording = true;
        _recordedDuration = _elapsed;
        _playbackPosition = Duration.zero;
      });
      AudioSpectrum? spectrum;
      try {
        final result = WavSpectrumAnalyzer.analyze(bytes);
        spectrum = result;
        if (!mounted) return;
        setState(() {
          _spectrum = result;
          _recordedDuration = result.duration;
          _analysisMessage = result.hasSignal
              ? 'تحليل محلي لإشارة PCM من التسجيل المحفوظ.'
              : 'حُفظ التسجيل؛ لم تُقَس إشارة فوق مستوى الصمت.';
        });
      } on FormatException catch (error) {
        if (mounted) setState(() => _analysisMessage = error.message);
      }
      await _saveRecordingToLibrary(
        path: path,
        spectrum: spectrum,
        duration: spectrum?.duration ?? _elapsed,
      );
      if (limitReached) {
        _showMessage('اكتمل التسجيل عند بلوغ الحد الوقائي البالغ دقيقة واحدة.');
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _analysisMessage = error is FormatException
              ? error.message
              : 'تعذّر تحليل التسجيل؛ إن حُفظ الملف فبإمكانك محاولة تشغيله.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _saveRecordingToLibrary({
    required String path,
    required AudioSpectrum? spectrum,
    required Duration duration,
  }) async {
    final details = await showBirdRecordingFormDialog(context);
    if (!mounted) return;
    if (details == null) {
      _showMessage(
          'بقي التسجيل متاحاً في الجلسة الحالية ولم يُضف إلى المكتبة.');
      return;
    }
    try {
      final store = await BirdLibraryStore.open();
      await store.addRecording(
        birdName: details.birdName,
        audioPath: path,
        duration: duration,
        spectrum: spectrum,
        imageSourcePath: details.imageSourcePath,
      );
      if (mounted) _showMessage('تم حفظ التسجيل في مكتبة الأصوات.');
    } catch (_) {
      if (mounted) _showMessage('تعذّر إضافة التسجيل إلى المكتبة المحلية.');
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
        await _player.pause();
        if (mounted) setState(() => _isPlaying = false);
        return;
      }
      final duration = _spectrum?.duration ?? _recordedDuration;
      if (_playbackStarted && _playbackPosition < duration) {
        await _player.resume();
      } else {
        await _player.play(DeviceFileSource(path));
        _playbackStarted = true;
      }
      if (mounted) setState(() => _isPlaying = true);
    } catch (_) {
      _showMessage('تعذّر تشغيل ملف التسجيل على هذا الجهاز.');
    }
  }

  void _seekPlayback(double milliseconds) {
    setState(() {
      _playbackPosition = Duration(milliseconds: milliseconds.round());
    });
  }

  Future<void> _finishSeek(double milliseconds) async {
    try {
      final position = Duration(milliseconds: milliseconds.round());
      final path = _recordingPath;
      if (!_playbackStarted && path != null) {
        await _player.play(DeviceFileSource(path), position: position);
        _playbackStarted = true;
        if (mounted) setState(() => _isPlaying = true);
      } else {
        await _player.seek(position);
        _playbackPosition = position;
        if (position >= (_spectrum?.duration ?? _recordedDuration)) {
          await _player.pause();
          if (mounted) {
            setState(() {
              _isPlaying = false;
              _playbackStarted = true;
            });
          }
        }
      }
    } catch (_) {
      _showMessage('تعذّر نقل موضع التشغيل.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final chartHeight =
                (constraints.maxHeight * 0.39).clamp(215.0, 265.0).toDouble();
            return SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BrandHeader(onOpenLibrary: _openLibrary),
                  const SizedBox(height: 20),
                  const HeroSection(),
                  const SizedBox(height: 20),
                  AudioInstrument(
                    frames: _spectrum?.frames ?? const <List<double>>[],
                    hasSavedSample: _hasSavedRecording,
                    sampleRate: _spectrum?.sampleRate,
                    duration: _spectrum?.duration ??
                        (_hasSavedRecording ? _recordedDuration : null),
                    isRecording: _isRecording,
                    isPlaying: _isPlaying,
                    playbackPosition: _playbackPosition,
                    height: chartHeight,
                  ),
                  const SizedBox(height: 20),
                  RecordingControls(
                    isRecording: _isRecording,
                    isSaving: _isSaving,
                    hasRecording: _hasSavedRecording,
                    duration: _isRecording || _isSaving
                        ? _elapsed
                        : _recordedDuration,
                    liveDbfs: _liveDbfs,
                    onToggle: _isSaving ? null : _toggleRecording,
                  ),
                  if (_analysisMessage != null && _hasSavedRecording) ...[
                    const SizedBox(height: 8),
                    _AnalysisNote(message: _analysisMessage!),
                  ],
                  if (_spectrum != null && _hasSavedRecording) ...[
                    AnalysisSummary(
                      spectrum: _spectrum!,
                      isPlaying: _isPlaying,
                      position: _playbackPosition,
                      duration: _spectrum!.duration,
                      onTogglePlayback: _togglePlayback,
                      onSeek: _seekPlayback,
                      onSeekEnd: _finishSeek,
                    ),
                  ] else if (_hasSavedRecording) ...[
                    _PlaybackOnly(
                      isPlaying: _isPlaying,
                      onTogglePlayback: _togglePlayback,
                    ),
                  ],
                  const SizedBox(height: 18),
                  const GenerationNotice(),
                  const SizedBox(height: 15),
                  const _LocalPrivacyNote(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnalysisNote extends StatelessWidget {
  const _AnalysisNote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 68, end: 4, top: 1),
        child: Text(
          message,
          style: const TextStyle(
            color: MantiqColors.quiet,
            fontSize: 10,
            height: 1.45,
          ),
        ),
      );
}

class _PlaybackOnly extends StatelessWidget {
  const _PlaybackOnly({
    required this.isPlaying,
    required this.onTogglePlayback,
  });

  final bool isPlaying;
  final VoidCallback onTogglePlayback;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          IconButton(
            key: const Key('play-recording'),
            onPressed: onTogglePlayback,
            tooltip: isPlaying ? 'إيقاف التشغيل' : 'تشغيل التسجيل',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: MantiqColors.signal,
              size: 22,
            ),
          ),
          Text(
            'تشغيل الملف المحفوظ · لم تتوفر قراءة طيفية',
            style: const TextStyle(color: MantiqColors.quiet, fontSize: 10),
          ),
        ],
      );
}

class _LocalPrivacyNote extends StatelessWidget {
  const _LocalPrivacyNote();

  @override
  Widget build(BuildContext context) => const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded, size: 14, color: MantiqColors.quiet),
          SizedBox(width: 7),
          Expanded(
            child: Text(
              'يبقى الملف على الجهاز. يقيس التحليل الطيف والسعة؛ ولا يتعرف على نوع الطائر أو يولّد صوتًا.',
              style: TextStyle(
                color: MantiqColors.quiet,
                fontSize: 9,
                height: 1.55,
              ),
            ),
          ),
        ],
      );
}
