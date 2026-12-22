import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// Shows a picture the user just picked, before it is uploaded.
///
/// [path] is what `ImagePickerService.pickImage` returned: a file path on
/// desktop and mobile, a `blob:` URL in the browser.
class PickedImage extends StatelessWidget {
  const PickedImage(
    this.path, {
    super.key,
    this.width,
    this.height,
    this.fit,
  });

  final String path;
  final double? width;
  final double? height;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Image.network(path, width: width, height: height, fit: fit);
    }
    return Image.file(File(path), width: width, height: height, fit: fit);
  }
}
