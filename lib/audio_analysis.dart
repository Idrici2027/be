import 'dart:math' as math;
import 'dart:typed_data';

/// A measured, compact spectrum derived from a 16-bit PCM WAV recording.
///
/// [frames] contains time slices of normalized magnitudes for drawing only;
/// peak/RMS fields retain absolute dBFS measurements from the PCM samples.
class AudioSpectrum {
  const AudioSpectrum({
    required this.frames,
    required this.sampleRate,
    required this.duration,
    required this.peakFrequencyHz,
    required this.peakLevelDbfs,
    required this.rmsDbfs,
  });

  final List<List<double>> frames;
  final int sampleRate;
  final Duration duration;
  final double? peakFrequencyHz;
  final double? peakLevelDbfs;
  final double? rmsDbfs;

  int get binCount => frames.isEmpty ? 0 : frames.first.length;
  double get maximumFrequency => sampleRate / 2;
  bool get hasSignal => peakLevelDbfs != null;
}

class WavSpectrumAnalyzer {
  WavSpectrumAnalyzer._();

  static const int _fftSize = 512;
  static const int _binCount = 64;
  static const int _maximumFrames = 32;

  /// Parses 16-bit integer PCM WAV data and returns a real short-time spectrum.
  /// Unsupported or corrupt input is rejected instead of fabricating results.
  static AudioSpectrum analyze(Uint8List bytes) {
    if (bytes.length < 44 ||
        _fourCc(bytes, 0) != 'RIFF' ||
        _fourCc(bytes, 8) != 'WAVE') {
      throw const FormatException('الملف ليس تسجيل WAV صالحًا.');
    }

    final view = ByteData.sublistView(bytes);
    final declaredRiffLength = view.getUint32(4, Endian.little);
    if (declaredRiffLength > bytes.length - 8) {
      throw const FormatException('ملف WAV مبتور أو تالف.');
    }
    int? format;
    int? channels;
    int? sampleRate;
    int? bitsPerSample;
    int? dataOffset;
    int? dataLength;

    var cursor = 12;
    while (cursor + 8 <= bytes.length) {
      final id = _fourCc(bytes, cursor);
      final length = view.getUint32(cursor + 4, Endian.little);
      final start = cursor + 8;
      if (start + length > bytes.length) {
        throw const FormatException('يحتوي WAV على كتلة بيانات مبتورة.');
      }
      final end = math.min(bytes.length, start + length).toInt();
      if (id == 'fmt ' && end - start >= 16) {
        format = view.getUint16(start, Endian.little);
        channels = view.getUint16(start + 2, Endian.little);
        sampleRate = view.getUint32(start + 4, Endian.little);
        bitsPerSample = view.getUint16(start + 14, Endian.little);
      } else if (id == 'data') {
        dataOffset = start;
        dataLength = end - start;
      }
      cursor = start + length + (length.isOdd ? 1 : 0);
    }

    if (format != 1 ||
        channels == null ||
        channels < 1 ||
        sampleRate == null ||
        sampleRate <= 0 ||
        bitsPerSample != 16 ||
        dataOffset == null ||
        dataLength == null) {
      throw const FormatException('يُدعم تحليل WAV بصيغة PCM ‏16-bit فقط.');
    }

    final bytesPerFrame = channels * 2;
    final sampleCount = dataLength ~/ bytesPerFrame;
    if (sampleCount == 0) {
      throw const FormatException('لا يحتوي التسجيل على بيانات صوتية.');
    }

    // Measure RMS across the complete recording without keeping a second copy
    // of the decoded samples in memory.
    var squaredSum = 0.0;
    for (var frame = 0; frame < sampleCount; frame++) {
      final sample = _readFrame(view, dataOffset, frame, channels);
      squaredSum += sample * sample;
    }
    final rms = math.sqrt(squaredSum / sampleCount);
    final rmsDbfs = rms > 1e-12 ? _toDbfs(rms) : null;

    final possibleFrames = math.max(1, sampleCount ~/ _fftSize).toInt();
    final frameCount = math.min(_maximumFrames, possibleFrames).toInt();
    final maxStart = math.max(0, sampleCount - _fftSize).toInt();
    final rawFrames = <List<double>>[];
    var globalMax = 0.0;
    var peakAmplitude = 0.0;
    var peakFrequencyHz = 0.0;

    for (var frameIndex = 0; frameIndex < frameCount; frameIndex++) {
      final startSample = frameCount == 1
          ? 0
          : (maxStart * frameIndex / (frameCount - 1)).round();
      final real = List<double>.filled(_fftSize, 0);
      final imaginary = List<double>.filled(_fftSize, 0);
      var windowSum = 0.0;

      for (var i = 0; i < _fftSize; i++) {
        final sampleIndex = startSample + i;
        if (sampleIndex >= sampleCount) break;
        final window = 0.5 - 0.5 * math.cos(2 * math.pi * i / (_fftSize - 1));
        real[i] = _readFrame(view, dataOffset, sampleIndex, channels) * window;
        windowSum += window;
      }

      _fft(real, imaginary);
      final linearMagnitudes = List<double>.filled(_fftSize ~/ 2, 0);
      var framePeakBin = 0;
      var framePeakAmplitude = 0.0;
      for (var bin = 1; bin < _fftSize ~/ 2; bin++) {
        final magnitude =
            math.sqrt(real[bin] * real[bin] + imaginary[bin] * imaginary[bin]);
        linearMagnitudes[bin] = magnitude;
        final amplitude = windowSum == 0 ? 0.0 : 2 * magnitude / windowSum;
        if (amplitude > framePeakAmplitude) {
          framePeakAmplitude = amplitude;
          framePeakBin = bin;
        }
      }
      // Interpolate only after every FFT bin exists; otherwise the right
      // neighbour is still zero and biases the estimated frequency.
      if (framePeakAmplitude > peakAmplitude) {
        peakAmplitude = framePeakAmplitude;
        final offset = _parabolicPeakOffset(linearMagnitudes, framePeakBin);
        peakFrequencyHz = (framePeakBin + offset) * sampleRate / _fftSize;
      }

      final buckets = List<double>.filled(_binCount, 0);
      for (var bucket = 0; bucket < _binCount; bucket++) {
        final first = 1 + (bucket * (_fftSize ~/ 2 - 1) ~/ _binCount);
        final last = 1 + ((bucket + 1) * (_fftSize ~/ 2 - 1) ~/ _binCount);
        var sum = 0.0;
        var count = 0;
        for (var bin = first; bin < math.max(first + 1, last).toInt(); bin++) {
          sum += linearMagnitudes[bin];
          count++;
        }
        final value = count == 0 ? 0.0 : sum / count;
        buckets[bucket] = value;
        if (value > globalMax) globalMax = value;
      }
      rawFrames.add(buckets);
    }

    final normalization = globalMax > 1e-12 ? globalMax : 1.0;
    final relativeFrames = rawFrames
        .map((frame) =>
            frame.map((value) => value / normalization).toList(growable: false))
        .toList(growable: false);
    final durationMicros =
        (sampleCount * Duration.microsecondsPerSecond / sampleRate).round();

    return AudioSpectrum(
      frames: relativeFrames,
      sampleRate: sampleRate,
      duration: Duration(microseconds: durationMicros),
      peakFrequencyHz: peakAmplitude > 1e-12 ? peakFrequencyHz : null,
      peakLevelDbfs: peakAmplitude > 1e-12 ? _toDbfs(peakAmplitude) : null,
      rmsDbfs: rmsDbfs,
    );
  }

  static double _readFrame(
    ByteData view,
    int dataOffset,
    int frame,
    int channels,
  ) {
    var sum = 0.0;
    for (var channel = 0; channel < channels; channel++) {
      final offset = dataOffset + frame * channels * 2 + channel * 2;
      sum += view.getInt16(offset, Endian.little) / 32768.0;
    }
    return sum / channels;
  }

  static double _toDbfs(double amplitude) =>
      20 * math.log(amplitude.clamp(1e-12, 1.0)) / math.ln10;

  static double _parabolicPeakOffset(List<double> magnitudes, int bin) {
    if (bin <= 1 || bin >= magnitudes.length - 1) return 0;
    final left = math.log(math.max(magnitudes[bin - 1], 1e-18));
    final center = math.log(math.max(magnitudes[bin], 1e-18));
    final right = math.log(math.max(magnitudes[bin + 1], 1e-18));
    final denominator = left - 2 * center + right;
    if (denominator.abs() < 1e-12) return 0;
    return (0.5 * (left - right) / denominator).clamp(-0.5, 0.5).toDouble();
  }

  static String _fourCc(Uint8List bytes, int offset) =>
      String.fromCharCodes(bytes.sublist(offset, offset + 4));

  static void _fft(List<double> real, List<double> imaginary) {
    final n = real.length;
    var j = 0;
    for (var i = 1; i < n; i++) {
      var bit = n >> 1;
      while ((j & bit) != 0) {
        j ^= bit;
        bit >>= 1;
      }
      j ^= bit;
      if (i < j) {
        final realValue = real[i];
        real[i] = real[j];
        real[j] = realValue;
        final imaginaryValue = imaginary[i];
        imaginary[i] = imaginary[j];
        imaginary[j] = imaginaryValue;
      }
    }

    for (var length = 2; length <= n; length <<= 1) {
      final angle = -2 * math.pi / length;
      final stepReal = math.cos(angle);
      final stepImaginary = math.sin(angle);
      for (var offset = 0; offset < n; offset += length) {
        var twiddleReal = 1.0;
        var twiddleImaginary = 0.0;
        for (var k = 0; k < length ~/ 2; k++) {
          final even = offset + k;
          final odd = even + length ~/ 2;
          final productReal =
              twiddleReal * real[odd] - twiddleImaginary * imaginary[odd];
          final productImaginary =
              twiddleReal * imaginary[odd] + twiddleImaginary * real[odd];
          real[odd] = real[even] - productReal;
          imaginary[odd] = imaginary[even] - productImaginary;
          real[even] += productReal;
          imaginary[even] += productImaginary;
          final nextReal =
              twiddleReal * stepReal - twiddleImaginary * stepImaginary;
          twiddleImaginary =
              twiddleReal * stepImaginary + twiddleImaginary * stepReal;
          twiddleReal = nextReal;
        }
      }
    }
  }
}
