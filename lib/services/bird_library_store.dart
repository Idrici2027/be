import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../audio_analysis.dart';
import '../models/bird_recording.dart';

/// Offline-first JSON storage for recordings in the app's private documents.
class BirdLibraryStore {
  BirdLibraryStore({required this.directory});

  /// The library directory itself (the directory that contains birds.json).
  final Directory directory;

  static const String _metadataFileName = 'birds.json';
  static const Set<String> _imageExtensions = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
    '.heic',
    '.heif',
    '.tif',
    '.tiff',
  };

  Directory get _imagesDirectory =>
      Directory('${directory.path}${Platform.pathSeparator}images');

  File get _metadataFile =>
      File('${directory.path}${Platform.pathSeparator}$_metadataFileName');

  /// Opens the app-private `bird_library` directory, creating it if needed.
  static Future<BirdLibraryStore> open() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final libraryDirectory = Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}bird_library',
    );
    await libraryDirectory.create(recursive: true);
    return BirdLibraryStore(directory: libraryDirectory);
  }

  /// Reads records from disk, newest first. Only a missing file means empty.
  Future<List<BirdRecording>> load() async {
    final file = _metadataFile;
    if (!await file.exists()) return <BirdRecording>[];

    final String contents;
    try {
      contents = await file.readAsString();
    } on FileSystemException {
      rethrow;
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(contents);
    } on FormatException catch (error) {
      throw FormatException(
        'ملف مكتبة الطيور تالف ولا يمكن قراءة JSON: ${error.message}',
      );
    }
    if (decoded is! List) {
      throw const FormatException(
        'ملف مكتبة الطيور تالف: الجذر يجب أن يكون قائمة تسجيلات.',
      );
    }

    final records = <BirdRecording>[];
    for (var index = 0; index < decoded.length; index++) {
      final Object? value = decoded[index];
      if (value is! Map) {
        throw FormatException(
          'ملف مكتبة الطيور تالف: السجل رقم ${index + 1} ليس كائناً.',
        );
      }
      try {
        records.add(BirdRecording.fromJson(Map<String, dynamic>.from(value)));
      } on FormatException catch (error) {
        throw FormatException(
          'ملف مكتبة الطيور تالف عند السجل رقم ${index + 1}: ${error.message}',
        );
      } on TypeError {
        throw FormatException(
          'ملف مكتبة الطيور تالف: مفاتيح السجل رقم ${index + 1} غير صالحة.',
        );
      }
    }
    _sortNewestFirst(records);
    return records;
  }

  /// Adds a user-named recording and persists only genuine supplied analysis.
  Future<BirdRecording> addRecording({
    required String birdName,
    required String audioPath,
    required Duration duration,
    AudioSpectrum? spectrum,
    String? imageSourcePath,
    DateTime? createdAt,
  }) async {
    final name = birdName.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(
        birdName,
        'birdName',
        'لا يمكن أن يكون فارغاً.',
      );
    }

    await directory.create(recursive: true);
    final existing = await load();
    final id = _createUniqueId(existing);
    String? localImagePath;
    File? copiedImage;

    if (imageSourcePath != null) {
      final source = File(imageSourcePath);
      if (await source.exists()) {
        await _imagesDirectory.create(recursive: true);
        final extension = _imageExtension(source.path);
        copiedImage = File(
          '${_imagesDirectory.path}${Platform.pathSeparator}$id$extension',
        );
        await source.copy(copiedImage.path);
        localImagePath = copiedImage.path;
      }
    }

    final recording = BirdRecording(
      id: id,
      birdName: name,
      audioPath: audioPath,
      imagePath: localImagePath,
      createdAt: createdAt ?? DateTime.now(),
      durationMs: duration.inMilliseconds,
      sampleRate: spectrum?.sampleRate,
      peakFrequencyHz: spectrum?.peakFrequencyHz,
      peakLevelDbfs: spectrum?.peakLevelDbfs,
      rmsDbfs: spectrum?.rmsDbfs,
      hasSignal: spectrum?.hasSignal ?? false,
    );

    try {
      final updated = <BirdRecording>[...existing, recording]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      await _writeAtomically(updated);
    } catch (_) {
      if (copiedImage != null && await copiedImage.exists()) {
        await copiedImage.delete();
      }
      rethrow;
    }
    return recording;
  }

  /// Copies a user-selected photo into app storage and updates one record.
  Future<BirdRecording> updateImage({
    required String id,
    required String imageSourcePath,
  }) async {
    final records = await load();
    final index = records.indexWhere((record) => record.id == id);
    if (index < 0) throw StateError('لم يُعثر على التسجيل المطلوب.');

    final source = File(imageSourcePath);
    if (!await source.exists()) {
      throw FileSystemException(
        'ملف الصورة المختارة غير موجود.',
        imageSourcePath,
      );
    }

    await _imagesDirectory.create(recursive: true);
    final newImage = File(
      '${_imagesDirectory.path}${Platform.pathSeparator}'
      '${_createUniqueId(records)}${_imageExtension(source.path)}',
    );
    await source.copy(newImage.path);

    final previousImagePath = records[index].imagePath;
    records[index] = records[index].copyWith(imagePath: newImage.path);
    try {
      await _writeAtomically(records);
    } catch (_) {
      if (await newImage.exists()) await newImage.delete();
      rethrow;
    }

    if (previousImagePath != null) {
      try {
        await _deleteIfInside(previousImagePath, _imagesDirectory);
      } catch (_) {
        // The new image and metadata are already committed; a stale old copy
        // must not turn a successful image update into a reported failure.
      }
    }
    return records[index];
  }

  /// Removes the entry and its locally managed image and audio files.
  Future<void> deleteRecording(String id) async {
    final records = await load();
    final removed = records.where((record) => record.id == id).toList();
    if (removed.isEmpty) return;

    final updated = records.where((record) => record.id != id).toList();
    await _writeAtomically(updated);

    for (final record in removed) {
      final imagePath = record.imagePath;
      if (imagePath != null) {
        try {
          await _deleteIfInside(imagePath, _imagesDirectory);
        } catch (_) {
          // Metadata is already removed; orphan cleanup is best-effort.
        }
      }
      try {
        await _deleteManagedAudio(record.audioPath);
      } catch (_) {
        // Never report the committed metadata deletion as failed due to cleanup.
      }
    }
  }

  /// Deletes only WAV files named by this app's recorder in Documents.
  /// Records may contain arbitrary paths, so being below Documents alone is
  /// not enough to establish ownership of a file.
  Future<void> _deleteManagedAudio(String path) async {
    final file = File(path).absolute;
    final documentsPath = _normalizePath(directory.parent.path);
    if (_normalizePath(file.parent.path) != documentsPath) return;
    if (!RegExp(r'^mantiq_\d+\.wav$').hasMatch(file.uri.pathSegments.last)) {
      return;
    }
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file) return;
    if (await file.exists()) await file.delete();
  }

  Future<void> _writeAtomically(List<BirdRecording> records) async {
    await directory.create(recursive: true);
    final payload = jsonEncode(
      records.map((record) => record.toJson()).toList(),
    );
    final temporary = File(
      '${directory.path}${Platform.pathSeparator}'
      '.$_metadataFileName.${_createUniqueId(const <BirdRecording>[])}.tmp',
    );
    try {
      await temporary.writeAsString(payload, flush: true);
      // File.rename replaces an existing destination where the platform allows
      // it, keeping the metadata update atomic on normal local filesystems.
      await temporary.rename(_metadataFile.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  String _createUniqueId(List<BirdRecording> records) {
    final knownIds = records.map((record) => record.id).toSet();
    final random = Random.secure();
    while (true) {
      final id =
          'bird_${DateTime.now().microsecondsSinceEpoch}_'
          '${random.nextInt(1 << 32).toRadixString(16)}';
      final possibleImage = File(
        '${_imagesDirectory.path}${Platform.pathSeparator}$id.img',
      );
      if (!knownIds.contains(id) && !possibleImage.existsSync()) return id;
    }
  }

  String _imageExtension(String path) {
    final basename = path.split(RegExp(r'[/\\]')).last;
    final dot = basename.lastIndexOf('.');
    if (dot <= 0) return '.img';
    final extension = basename.substring(dot).toLowerCase();
    return _imageExtensions.contains(extension) ? extension : '.img';
  }

  Future<void> _deleteIfInside(String path, Directory trustedRoot) async {
    final file = File(path);
    if (!await file.exists()) return;
    if (!await _isWithin(file.path, trustedRoot)) return;
    await file.delete();
  }

  Future<bool> _isWithin(String path, Directory root) async {
    var candidate = _normalizePath(path);
    var trusted = _normalizePath(root.path);
    try {
      candidate = _normalizePath(await File(path).resolveSymbolicLinks());
    } on FileSystemException {
      // The lexical check below remains useful if symlink resolution is denied.
    }
    try {
      trusted = _normalizePath(await root.resolveSymbolicLinks());
    } on FileSystemException {
      // Fall back to the absolute, normalized root path.
    }
    final prefix = trusted.endsWith(Platform.pathSeparator)
        ? trusted
        : '$trusted${Platform.pathSeparator}';
    return candidate.startsWith(prefix);
  }

  String _normalizePath(String path) =>
      Uri.file(File(path).absolute.path).normalizePath().toFilePath();

  void _sortNewestFirst(List<BirdRecording> records) {
    records.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
}
