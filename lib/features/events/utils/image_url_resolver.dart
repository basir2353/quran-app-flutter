import '../../../core/network/auth_api_config.dart';

/// Resolves event (or other backend) image URLs so they load correctly on the device.
/// - Relative paths (e.g. /uploads/organizations/xxx.jpg) → prepend API base URL.
/// - localhost/127.0.0.1 URLs (from admin portal uploads) → replace with API base so the app can load from the same backend.
String? resolveImageUrl(String? url) {
  if (url == null || url.trim().isEmpty) return null;
  final u = url.trim();

  // Relative path: e.g. /uploads/organizations/xyz.jpg
  if (u.startsWith('/')) {
    final base = AuthApiConfig.baseUrl.endsWith('/')
        ? AuthApiConfig.baseUrl.substring(0, AuthApiConfig.baseUrl.length - 1)
        : AuthApiConfig.baseUrl;
    return '$base$u';
  }

  // Absolute URL: if host is localhost or 127.0.0.1, the app cannot load it on device/emulator — use backend base instead
  final uri = Uri.tryParse(u);
  if (uri != null &&
      uri.hasScheme &&
      (uri.host == 'localhost' || uri.host == '127.0.0.1')) {
    final baseUri = Uri.parse(AuthApiConfig.baseUrl);
    return Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.port,
      path: uri.path,
      query: uri.query,
    ).toString();
  }

  return u;
}
