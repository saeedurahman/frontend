import 'dart:io';
import 'dart:typed_data';

import 'package:frantend/core/platform/file_saver_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// What happened to a file handed to [FileShareService].
class SharedFile {
  const SharedFile({this.shared = false, this.savedPath});

  /// The system's share sheet took the file.
  final bool shared;

  /// Where the file was saved instead, for the user to attach by hand.
  final String? savedPath;
}

/// Hands a file to another app.
///
/// A phone opens its share sheet with the file attached. Windows cannot attach
/// a file to a WhatsApp chat, so the desktop version saves it and shows the
/// folder.
abstract class FileShareService {
  /// True where a file can be given straight to another app.
  bool get canShareFiles;

  Future<SharedFile> share(String fileName, Uint8List bytes, {String? text});

  Future<bool> shareText(String text, {String? subject});
}

class DesktopFileShareService implements FileShareService {
  const DesktopFileShareService(this._files);

  final FileSaverService _files;

  @override
  bool get canShareFiles => false;

  @override
  Future<SharedFile> share(
    String fileName,
    Uint8List bytes, {
    String? text,
  }) async {
    final path = await _files.saveBytes(fileName, bytes);
    await _files.openFolder(path);
    return SharedFile(savedPath: path);
  }

  @override
  Future<bool> shareText(String text, {String? subject}) async => false;
}

class MobileFileShareService implements FileShareService {
  const MobileFileShareService();

  @override
  bool get canShareFiles => true;

  @override
  Future<SharedFile> share(
    String fileName,
    Uint8List bytes, {
    String? text,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File(p.join(dir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf', name: safeName)],
        text: text,
      ),
    );
    return SharedFile(
      shared: result.status == ShareResultStatus.success,
      savedPath: file.path,
    );
  }

  @override
  Future<bool> shareText(String text, {String? subject}) async {
    final result = await SharePlus.instance.share(
      ShareParams(text: text, subject: subject),
    );
    return result.status == ShareResultStatus.success;
  }
}
