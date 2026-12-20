/// A locally stored bird recording and the measurements produced for it.
///
/// [birdName] is user-provided text; this model does not identify bird species.
class BirdRecording {
  const BirdRecording({
    required this.id,
    required this.birdName,
    required this.audioPath,
    this.imagePath,
    required this.createdAt,
    required this.durationMs,
    this.sampleRate,
    this.peakFrequencyHz,
    this.peakLevelDbfs,
    this.rmsDbfs,
    required this.hasSignal,
  });

  final String id;
  final String birdName;
  final String audioPath;
  final String? imagePath;
  final DateTime createdAt;
  final int durationMs;
  final int? sampleRate;
  final double? peakFrequencyHz;
  final double? peakLevelDbfs;
  final double? rmsDbfs;
  final bool hasSignal;

  BirdRecording copyWith({String? imagePath}) => BirdRecording(
    id: id,
    birdName: birdName,
    audioPath: audioPath,
    imagePath: imagePath ?? this.imagePath,
    createdAt: createdAt,
    durationMs: durationMs,
    sampleRate: sampleRate,
    peakFrequencyHz: peakFrequencyHz,
    peakLevelDbfs: peakLevelDbfs,
    rmsDbfs: rmsDbfs,
    hasSignal: hasSignal,
  );

  factory BirdRecording.fromJson(Map<String, dynamic> json) {
    return BirdRecording(
      id: _requiredString(json, 'id'),
      birdName: _requiredString(json, 'birdName'),
      audioPath: _requiredString(json, 'audioPath'),
      imagePath: _nullableString(json, 'imagePath'),
      createdAt: _dateTime(json, 'createdAt'),
      durationMs: _integer(json, 'durationMs'),
      sampleRate: _nullableInteger(json, 'sampleRate'),
      peakFrequencyHz: _nullableDouble(json, 'peakFrequencyHz'),
      peakLevelDbfs: _nullableDouble(json, 'peakLevelDbfs'),
      rmsDbfs: _nullableDouble(json, 'rmsDbfs'),
      hasSignal: _boolean(json, 'hasSignal'),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'birdName': birdName,
    'audioPath': audioPath,
    'imagePath': imagePath,
    'createdAt': createdAt.toIso8601String(),
    'durationMs': durationMs,
    'sampleRate': sampleRate,
    'peakFrequencyHz': peakFrequencyHz,
    'peakLevelDbfs': peakLevelDbfs,
    'rmsDbfs': rmsDbfs,
    'hasSignal': hasSignal,
  };

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('حقل "$key" مطلوب ويجب أن يكون نصاً.');
  }

  static String? _nullableString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is String) return value;
    throw FormatException('حقل "$key" يجب أن يكون نصاً أو null.');
  }

  static DateTime _dateTime(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } on FormatException {
        throw FormatException('حقل "$key" لا يحتوي تاريخاً صالحاً.');
      }
    }
    throw FormatException('حقل "$key" مطلوب ويجب أن يكون تاريخاً نصياً.');
  }

  static int _integer(Map<String, dynamic> json, String key) {
    final value = json[key];
    final number = _number(value, key);
    if (number == null) {
      throw FormatException('حقل "$key" مطلوب ويجب أن يكون رقماً صحيحاً.');
    }
    return number.toInt();
  }

  static int? _nullableInteger(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    return _number(value, key)!.toInt();
  }

  static double? _nullableDouble(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    return _number(value, key)!.toDouble();
  }

  static num? _number(Object? value, String key) {
    final num? number;
    if (value is num) {
      number = value;
    } else if (value is String) {
      number = num.tryParse(value.trim());
    } else {
      number = null;
    }
    if (number == null || !number.isFinite) {
      throw FormatException('حقل "$key" يجب أن يكون رقماً صالحاً أو null.');
    }
    return number;
  }

  static bool _boolean(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is bool) return value;
    if (value == 1 || value == '1' || value == 'true') return true;
    if (value == 0 || value == '0' || value == 'false') return false;
    throw FormatException('حقل "$key" مطلوب ويجب أن يكون قيمة منطقية.');
  }
}
