import 'dart:math' as math;
import 'dart:typed_data';

/// A compact, dependency-free analysis of PCM WAV recordings.
///
/// [frames] contains time slices; each slice contains normalized magnitudes
/// from low to high frequency. No synthetic audio values are generated.
class AudioSpectrum {
  const AudioSpectrum({
    required this.frames,
    required this.sampleRate,
    required this.duration,
  });

  final List<List<double>> frames;
  final int sampleRate;
  final Duration duration;

  int get binCount => frames.isEmpty ? 0 : frames.first.length;
  double get maximumFrequency => sampleRate / 2;
}

class WavSpectrumAnalyzer {
  WavSpectrumAnalyzer._();

  static const int _fftSize = 512;
  static const int _binCount = 64;
  static const int _maximumFrames = 32;

  /// Parses 16-bit integer PCM WAV data and returns a real, normalized
  /// short-time spectrum. Unsupported/corrupt audio is rejected explicitly.
  static AudioSpectrum analyze(Uint8List bytes) {
    if (bytes.length < 44 ||
        _fourCc(bytes, 0) != 'RIFF' ||
        _fourCc(bytes, 8) != 'WAVE') {
      throw const FormatException('الملف ليس تسجيل WAV صالحًا.');
    }

    final view = ByteData.sublistView(bytes);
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
        bitsPerSample != 16 ||
        dataOffset == null ||
        dataLength == null) {
      throw const FormatException(
          'يُدعم تحليل تسجيل WAV بصيغة PCM ‏16-bit فقط.');
    }

    final bytesPerFrame = channels * 2;
    final sampleCount = dataLength ~/ bytesPerFrame;
    if (sampleCount == 0) {
      throw const FormatException('لا يحتوي التسجيل على بيانات صوتية.');
    }

    final possibleFrames = math.max(1, sampleCount ~/ _fftSize).toInt();
    final frameCount = math.min(_maximumFrames, possibleFrames).toInt();
    final maxStart = math.max(0, sampleCount - _fftSize).toInt();
    final rawFrames = <List<double>>[];
    var globalMax = 0.0;

    for (var frameIndex = 0; frameIndex < frameCount; frameIndex++) {
      final startSample = frameCount == 1
          ? 0
          : (maxStart * frameIndex / (frameCount - 1)).round();
      final real = List<double>.filled(_fftSize, 0);
      final imaginary = List<double>.filled(_fftSize, 0);

      for (var i = 0; i < _fftSize; i++) {
        final sampleIndex = startSample + i;
        if (sampleIndex >= sampleCount) break;
        var sample = 0.0;
        for (var channel = 0; channel < channels; channel++) {
          final offset = dataOffset + sampleIndex * bytesPerFrame + channel * 2;
          sample += view.getInt16(offset, Endian.little) / 32768.0;
        }
        sample /= channels;
        final window = 0.5 - 0.5 * math.cos(2 * math.pi * i / (_fftSize - 1));
        real[i] = sample * window;
      }

      _fft(real, imaginary);
      final magnitudes = List<double>.filled(_binCount, 0);
      for (var bucket = 0; bucket < _binCount; bucket++) {
        final first = 1 + (bucket * (_fftSize ~/ 2 - 1) ~/ _binCount);
        final last = 1 + ((bucket + 1) * (_fftSize ~/ 2 - 1) ~/ _binCount);
        var sum = 0.0;
        var count = 0;
        for (var bin = first; bin < math.max(first + 1, last).toInt(); bin++) {
          final magnitude = math
              .sqrt(real[bin] * real[bin] + imaginary[bin] * imaginary[bin]);
          sum += magnitude;
          count++;
        }
        final value = count == 0 ? 0.0 : sum / count;
        magnitudes[bucket] = value;
        if (value > globalMax) globalMax = value;
      }
      rawFrames.add(magnitudes);
    }

    if (globalMax <= 1e-12) {
      throw const FormatException(
          'لم يُعثر على إشارة صوتية قابلة للتحليل في التسجيل.');
    }

    final normalized = rawFrames
        .map((frame) =>
            frame.map((value) => value / globalMax).toList(growable: false))
        .toList(growable: false);
    final durationMicros =
        (sampleCount * Duration.microsecondsPerSecond / sampleRate).round();
    return AudioSpectrum(
      frames: normalized,
      sampleRate: sampleRate,
      duration: Duration(microseconds: durationMicros),
    );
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
