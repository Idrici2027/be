import 'dart:io';

import 'package:beapp/audio_analysis.dart';
import 'package:beapp/services/bird_library_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temporaryRoot;
  late Directory libraryDirectory;
  late BirdLibraryStore store;

  setUp(() async {
    temporaryRoot = await Directory.systemTemp.createTemp('bird_library_test_');
    libraryDirectory = Directory('${temporaryRoot.path}/bird_library');
    store = BirdLibraryStore(directory: libraryDirectory);
  });

  tearDown(() async {
    if (await temporaryRoot.exists()) {
      await temporaryRoot.delete(recursive: true);
    }
  });

  test('adds and reopens a recording with its name and local paths', () async {
    final audioFile = File('${temporaryRoot.path}/capture.wav');
    await audioFile.writeAsBytes(<int>[1, 2, 3, 4]);

    final added = await store.addRecording(
      birdName: 'بلبل',
      audioPath: audioFile.path,
      duration: const Duration(milliseconds: 1250),
      createdAt: DateTime.utc(2026, 1, 2, 3, 4),
    );
    final reopened = await BirdLibraryStore(directory: libraryDirectory).load();

    expect(reopened, hasLength(1));
    expect(reopened.single.id, added.id);
    expect(reopened.single.birdName, 'بلبل');
    expect(reopened.single.audioPath, audioFile.path);
    expect(reopened.single.imagePath, isNull);
    expect(reopened.single.durationMs, 1250);
    expect(reopened.single.createdAt, DateTime.utc(2026, 1, 2, 3, 4));
    expect(reopened.single.hasSignal, isFalse);
    expect(reopened.single.sampleRate, isNull);
    expect(reopened.single.peakFrequencyHz, isNull);
    expect(reopened.single.peakLevelDbfs, isNull);
    expect(reopened.single.rmsDbfs, isNull);
  });

  test('copies an image into the internal image directory', () async {
    final imageSource = File('${temporaryRoot.path}/bird.png');
    final imageBytes = <int>[137, 80, 78, 71, 13, 10, 26, 10, 5, 6];
    await imageSource.writeAsBytes(imageBytes);

    final added = await store.addRecording(
      birdName: 'حمامة',
      audioPath: '${temporaryRoot.path}/recording.wav',
      duration: const Duration(seconds: 2),
      imageSourcePath: imageSource.path,
    );

    expect(added.imagePath, isNotNull);
    expect(added.imagePath, contains('/bird_library/images/'));
    expect(added.imagePath, endsWith('.png'));
    expect(await File(added.imagePath!).readAsBytes(), imageBytes);
    expect((await store.load()).single.imagePath, added.imagePath);
  });

  test('records only measurements from a supplied AudioSpectrum', () async {
    const spectrum = AudioSpectrum(
      frames: <List<double>>[],
      sampleRate: 44100,
      duration: Duration(seconds: 3),
      peakFrequencyHz: 812.5,
      peakLevelDbfs: -4.25,
      rmsDbfs: -12.5,
    );

    final added = await store.addRecording(
      birdName: 'اسم يدوي',
      audioPath: '${temporaryRoot.path}/capture.wav',
      duration: const Duration(seconds: 3),
      spectrum: spectrum,
    );

    expect(added.sampleRate, 44100);
    expect(added.peakFrequencyHz, 812.5);
    expect(added.peakLevelDbfs, -4.25);
    expect(added.rmsDbfs, -12.5);
    expect(added.hasSignal, isTrue);
  });

  test('returns recordings newest first', () async {
    await store.addRecording(
      birdName: 'الأقدم',
      audioPath: '${temporaryRoot.path}/older.wav',
      duration: Duration.zero,
      createdAt: DateTime.utc(2025),
    );
    await store.addRecording(
      birdName: 'الأحدث',
      audioPath: '${temporaryRoot.path}/newer.wav',
      duration: Duration.zero,
      createdAt: DateTime.utc(2026),
    );

    expect(
      (await store.load()).map((record) => record.birdName).toList(),
      <String>['الأحدث', 'الأقدم'],
    );
  });

  test('rejects an empty or whitespace-only bird name', () async {
    await expectLater(
      store.addRecording(
        birdName: '   ',
        audioPath: '${temporaryRoot.path}/capture.wav',
        duration: Duration.zero,
      ),
      throwsArgumentError,
    );
    expect(await store.load(), isEmpty);
  });

  test('adds or replaces a saved recording photo later', () async {
    final initialSource = File('${temporaryRoot.path}/initial.png');
    final replacementSource = File('${temporaryRoot.path}/replacement.jpg');
    await initialSource.writeAsBytes(<int>[1, 2, 3]);
    await replacementSource.writeAsBytes(<int>[4, 5, 6, 7]);
    final added = await store.addRecording(
      birdName: 'شحرور',
      audioPath: '${temporaryRoot.path}/song.wav',
      duration: const Duration(seconds: 2),
      imageSourcePath: initialSource.path,
    );
    final oldCopy = File(added.imagePath!);

    final updated = await store.updateImage(
      id: added.id,
      imageSourcePath: replacementSource.path,
    );
    final reopened = (await store.load()).single;

    expect(updated.imagePath, endsWith('.jpg'));
    expect(reopened.imagePath, updated.imagePath);
    expect(await File(updated.imagePath!).readAsBytes(), <int>[4, 5, 6, 7]);
    expect(await oldCopy.exists(), isFalse);
    expect(await replacementSource.exists(), isTrue);
    expect(reopened.birdName, 'شحرور');
    expect(reopened.audioPath, added.audioPath);
  });

  test(
    'deletes the JSON entry and its app-local image and WAV files',
    () async {
      final audioFile = File('${temporaryRoot.path}/mantiq_123456789.wav');
      final imageSource = File('${temporaryRoot.path}/bird.jpeg');
      await audioFile.writeAsBytes(<int>[1, 2, 3]);
      await imageSource.writeAsBytes(<int>[4, 5, 6]);
      final added = await store.addRecording(
        birdName: 'سنونو',
        audioPath: audioFile.path,
        duration: const Duration(seconds: 1),
        imageSourcePath: imageSource.path,
      );
      final copiedImage = File(added.imagePath!);

      await store.deleteRecording(added.id);

      expect(await store.load(), isEmpty);
      expect(await audioFile.exists(), isFalse);
      expect(await copiedImage.exists(), isFalse);
      expect(await imageSource.exists(), isTrue);
    },
  );

  test(
    'does not delete an unrelated file from the documents directory',
    () async {
      final userFile = File('${temporaryRoot.path}/notes.wav');
      await userFile.writeAsBytes(<int>[8, 9, 10]);
      final added = await store.addRecording(
        birdName: 'ملف ليس تابعاً للتطبيق',
        audioPath: userFile.path,
        duration: const Duration(seconds: 1),
      );

      await store.deleteRecording(added.id);

      expect(await store.load(), isEmpty);
      expect(await userFile.exists(), isTrue);
      expect(await userFile.readAsBytes(), <int>[8, 9, 10]);
    },
  );

  test('does not delete symbolic links named like app recordings', () async {
    final target = File('${temporaryRoot.path}/keep.wav');
    final link = Link('${temporaryRoot.path}/mantiq_987654321.wav');
    await target.writeAsBytes(<int>[11, 12, 13]);
    await link.create(target.path);
    final added = await store.addRecording(
      birdName: 'رابط رمزي',
      audioPath: link.path,
      duration: const Duration(seconds: 1),
    );

    await store.deleteRecording(added.id);

    expect(await store.load(), isEmpty);
    expect(await link.exists(), isTrue);
    expect(await target.exists(), isTrue);
    expect(await target.readAsBytes(), <int>[11, 12, 13]);
  });

  test(
    'reports corrupt JSON rather than silently treating it as empty',
    () async {
      await libraryDirectory.create(recursive: true);
      await File(
        '${libraryDirectory.path}/birds.json',
      ).writeAsString('{broken');

      await expectLater(store.load(), throwsA(isA<FormatException>()));
    },
  );
}
