import 'package:frantend/core/constants/api_constants.dart';

/// Sized image URLs.
///
/// Product photos and demo covers live on Cloudinary, which resizes and
/// re-encodes on the fly when the delivery URL carries a transformation
/// (`.../image/upload/w_300,c_limit,q_auto,f_auto/v123/file.jpg`). A list
/// asks for a small thumbnail instead of the full upload (often 100-200 KB),
/// and the detail screen for a larger one. Any other URL is returned as is.
abstract final class ImageUrls {
  /// A stored image path made usable: full URLs as they are, server paths
  /// ("/media/...") against the API host, anything else null.
  static String? absolute(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      final base = Uri.tryParse(ApiConstants.baseUrl);
      if (base != null && base.hasAuthority) {
        return '${base.scheme}://${base.authority}$trimmed';
      }
    }
    return null;
  }

  /// Cards, grid tiles and list rows (96 dp at up to 3x).
  static const thumbWidth = 300;

  /// Wide cards (the demo business covers).
  static const coverWidth = 720;

  /// Full-width detail images.
  static const detailWidth = 1080;

  static String? thumbnail(String? url) => sized(url, thumbWidth);
  static String? cover(String? url) => sized(url, coverWidth);
  static String? detail(String? url) => sized(url, detailWidth);

  static const _marker = '/image/upload/';

  /// [url] limited to [width] pixels (never upscaled), automatic quality and
  /// format. Unchanged when it is not a Cloudinary upload URL or already
  /// carries a transformation.
  static String? sized(String? url, int width) {
    if (url == null || url.isEmpty) return url;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.host.endsWith('res.cloudinary.com')) return url;
    final at = url.indexOf(_marker);
    if (at < 0) return url;
    final rest = url.substring(at + _marker.length);
    final firstSegment = rest.split('/').first;
    // Already transformed ("w_300,...", "c_fill,...", "t_named").
    if (_isTransformation(firstSegment)) return url;
    return '${url.substring(0, at + _marker.length)}'
        'w_$width,c_limit,q_auto,f_auto/$rest';
  }

  static final _transformation = RegExp(r'^([a-z]{1,3}_[^/]+)(,[a-z]{1,3}_[^/]+)*$');

  static bool _isTransformation(String segment) =>
      !RegExp(r'^v\d+$').hasMatch(segment) &&
      _transformation.hasMatch(segment);
}
