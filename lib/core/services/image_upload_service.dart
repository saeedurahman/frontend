import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart' show XFile;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/network/dio_client.dart';
import 'package:injectable/injectable.dart';

class ImageUploadException implements Exception {
  ImageUploadException(this.message);

  final String message;

  @override
  String toString() => message;
}

@lazySingleton
class ImageUploadService {
  ImageUploadService({DioClient? dioClient, Dio? dio})
      : _dio = dio ?? dioClient?.dio ?? Dio();

  final Dio _dio;

  Future<String> uploadImage(
    File imageFile, {
    String? folder,
  }) async {
    final fileName = imageFile.path.split(RegExp(r'[\\/]')).last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(imageFile.path, filename: fileName),
    });
    return _post(formData);
  }

  Future<String> _post(FormData formData) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiConstants.uploadsImage,
        data: formData,
      );

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data != null) {
        final url = response.data!['url'];
        if (url is String && url.isNotEmpty) {
          return url;
        }
      }
      throw ImageUploadException('Image upload failed — no URL returned');
    } on DioException catch (e) {
      if (e.response?.statusCode == 413) {
        throw ImageUploadException(
            'Image is too large. Please select an image under 5 MB.');
      }
      if (e.response?.statusCode == 415) {
        throw ImageUploadException(
            'Unsupported format. Please select a JPG, PNG, WebP or GIF.');
      }
      final data = e.response?.data;
      String? detail;
      if (data is Map) {
        detail = data['detail']?.toString() ?? data['message']?.toString();
      }
      throw ImageUploadException(detail ?? e.message ?? 'Image upload failed');
    }
  }
}

/// Uploads a picture the user just picked, on every platform.
///
/// [path] is what `ImagePickerService.pickImage` returned: a file path on
/// desktop and mobile, a `blob:` URL in the browser (where there are no files
/// to open, so the bytes are read from the page instead).
Future<String> uploadPickedImage(
  ImageUploadService service,
  String path, {
  String? folder,
}) async {
  if (!kIsWeb) return service.uploadImage(File(path), folder: folder);
  final bytes = await XFile(path).readAsBytes();
  final type = _sniffImageType(bytes);
  final formData = FormData.fromMap({
    'file': MultipartFile.fromBytes(
      bytes,
      filename: 'image.${type.ext}',
      contentType: DioMediaType.parse(type.mime),
    ),
  });
  return service._post(formData);
}

/// The browser gives no file name, so the type comes from the bytes' header.
({String mime, String ext}) _sniffImageType(Uint8List b) {
  bool starts(List<int> sig) =>
      b.length >= sig.length && [for (var i = 0; i < sig.length; i++) b[i] == sig[i]].every((e) => e);
  if (starts(const [0x89, 0x50, 0x4E, 0x47])) return (mime: 'image/png', ext: 'png');
  if (starts(const [0x47, 0x49, 0x46, 0x38])) return (mime: 'image/gif', ext: 'gif');
  if (starts(const [0x52, 0x49, 0x46, 0x46]) &&
      b.length > 11 &&
      b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
    return (mime: 'image/webp', ext: 'webp');
  }
  return (mime: 'image/jpeg', ext: 'jpg');
}
