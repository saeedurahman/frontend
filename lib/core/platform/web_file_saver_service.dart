import 'dart:io' show File;
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:frantend/core/platform/file_saver_service.dart';
import 'package:path/path.dart' as p;

/// Browser implementation of [FileSaverService].
///
/// A browser has no folders to pick and no paths to write: saving means "the
/// browser downloads the file" and picking means "the user chooses a file and
/// the page reads its bytes". So the "path" this service hands around is only
/// the file's *name*; the picked file's bytes are kept here until read.
class WebFileSaverService implements FileSaverService {
  WebFileSaverService();

  final Map<String, fs.XFile> _picked = {};

  /// Where this service puts files, as shown in "saved to ..." messages.
  static const downloadsLabel = 'your Downloads folder';

  @override
  Future<String?> chooseSavePath(
    String suggestedName, {
    List<String> extensions = const [],
  }) async {
    // No dialog: the browser decides where the download goes.
    final clean = WindowsFileSaverService.sanitizeFileName(suggestedName);
    return FileSaverService.normalizeFilePath(
      clean,
      defaultExtension: extensions.isNotEmpty ? extensions.first : null,
    );
  }

  @override
  Future<String> saveBytesToPath(String path, Uint8List bytes) async {
    final name = WindowsFileSaverService.sanitizeFileName(p.basename(path));
    await fs.XFile.fromData(
      bytes,
      name: name,
      mimeType: _mimeFor(name),
    ).saveTo(name);
    return name;
  }

  @override
  Future<String?> saveFileWithDialog(
    String suggestedName,
    Uint8List bytes, {
    List<String> extensions = const [],
  }) async {
    final path = await chooseSavePath(suggestedName, extensions: extensions);
    if (path == null) return null;
    return saveBytesToPath(path, bytes);
  }

  @override
  Future<String> saveBytes(String fileName, Uint8List bytes) =>
      saveBytesToPath(WindowsFileSaverService.sanitizeFileName(fileName), bytes);

  @override
  Future<String?> pickFile({
    List<String> extensions = const [],
    String? label,
  }) async {
    final fs.XFile? file = await fs.openFile(
      acceptedTypeGroups: extensions.isNotEmpty
          ? [fs.XTypeGroup(label: label ?? 'Files', extensions: extensions)]
          : const <fs.XTypeGroup>[],
    );
    if (file == null) return null;
    final key = file.name.isEmpty ? 'file' : file.name;
    _picked[key] = file;
    return key;
  }

  /// The bytes of a file returned by [pickFile] (the "path" is its name).
  Future<Uint8List> readBytes(String path) async {
    final file = _picked[path];
    if (file == null) {
      throw StateError('No picked file named "$path"; pick it again.');
    }
    return file.readAsBytes();
  }

  @override
  Future<void> openFile(String filePath) async {}

  @override
  Future<void> openFolder(String filePath) async {}

  @override
  File readFile(String path) =>
      throw UnsupportedError('Files on disk are not reachable from a browser.');

  static String? _mimeFor(String name) {
    final ext = p.extension(name).toLowerCase();
    return switch (ext) {
      '.pdf' => 'application/pdf',
      '.csv' => 'text/csv',
      '.xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      '.txt' => 'text/plain',
      '.json' => 'application/json',
      '.png' => 'image/png',
      '.jpg' || '.jpeg' => 'image/jpeg',
      _ => null,
    };
  }
}
