/// Typical `user@host.tld` shape (requires at least one dot after @).
///
/// Returns `null` when [raw] is empty so callers can combine with a "Required" check.
String? emailFormatValidationMessage(String? raw) {
  final v = raw?.trim() ?? '';
  if (v.isEmpty) return null;
  final email = RegExp(r'^[a-zA-Z0-9._%+-]+@([a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}$');
  if (!email.hasMatch(v)) {
    return 'Enter a valid email address';
  }
  return null;
}
