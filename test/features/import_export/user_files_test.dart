import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/import_export/data/user_files.dart';

/// Answers the file dialog with [path], or cancels it if that's null.
class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.path);

  final String? path;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final path = this.path;
    if (path == null) return null;
    return FilePickerResult([
      PlatformFile(name: path.split('/').last, path: path, size: 0),
    ]);
  }
}

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('user_files_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<({String name, String content})?> open(String? path) {
    FilePicker.platform = _FakeFilePicker(path);
    return const UserFiles().open(types: ['csv']);
  }

  Matcher failsWith(String message) => throwsA(
    isA<UserFileException>().having((e) => '$e', 'message', contains(message)),
  );

  test('opens UTF-8 text', () async {
    final file = File('${dir.path}/a.csv')..writeAsStringSync('Español');

    expect(await open(file.path), (name: 'a.csv', content: 'Español'));
  });

  test('is null when cancelled', () async {
    expect(await open(null), isNull);
  });

  test('says which file is not UTF-8, or is gone', () async {
    final file = File('${dir.path}/a.csv')
      ..writeAsBytesSync(latin1.encode('Español'));

    await expectLater(
      open(file.path),
      failsWith("Can't read a.csv: the file isn't UTF-8 text"),
    );
    await expectLater(
      open('${dir.path}/gone.csv'),
      failsWith("Can't read gone.csv"),
    );
  });
}
