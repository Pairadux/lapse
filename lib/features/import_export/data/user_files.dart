import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

final userFilesProvider = Provider<UserFiles>((ref) => const UserFiles());

/// Text files the user saves from the app, or opens in it.
class UserFiles {
  const UserFiles();

  /// Saves [content] where the user chooses, or hands it to the share sheet on
  /// a phone. Returns false if they cancelled.
  Future<bool> save(
    String content, {
    required String name,
    required String type,
    required String mimeType,
  }) async {
    if (Platform.isAndroid || Platform.isIOS) {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$name.$type');
      await file.writeAsString(content);
      return shareFile(file.path, mimeType: mimeType);
    }
    final location = await getSaveLocation(
      suggestedName: '$name.$type',
      acceptedTypeGroups: [
        XTypeGroup(label: type.toUpperCase(), extensions: [type]),
      ],
    );
    if (location == null) return false;
    await File(location.path).writeAsString(content);
    return true;
  }

  /// Reads a file the user chooses, or returns null if they cancelled.
  ///
  /// Throws [UserFileException] if it can't be read as text.
  Future<({String name, String content})?> open({
    required List<String> types,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: types,
    );
    final picked = result?.files.single;
    final path = picked?.path;
    if (picked == null || path == null) return null;
    try {
      return (
        name: picked.name,
        content: utf8.decode(await File(path).readAsBytes()),
      );
    } on FormatException {
      throw UserFileException(
        "Can't read ${picked.name}: the file isn't UTF-8 text. Save it as "
        'UTF-8 and try again',
      );
    } on FileSystemException catch (e) {
      throw UserFileException("Can't read ${picked.name}: ${e.message}");
    }
  }
}

/// Opens the share sheet for the file at [path]. Returns false if the user
/// cancelled.
///
/// The sheet comes from the middle of the screen: iOS needs a position, and
/// refuses to open it without one.
@visibleForTesting
Future<bool> shareFile(String path, {required String mimeType}) async {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
  final result = await Share.shareXFiles(
    [XFile(path, mimeType: mimeType)],
    sharePositionOrigin: Rect.fromCenter(
      center: screen.center,
      width: 1,
      height: 1,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}

/// Why a file couldn't be opened, worded for the user.
class UserFileException implements Exception {
  final String message;

  const UserFileException(this.message);

  @override
  String toString() => message;
}
