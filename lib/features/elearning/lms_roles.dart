/// LMS list source: staff use [GET /api/lms/courses], learners use [GET /api/lms/catalog].
bool isLmsStaffUser(Map<String, dynamic>? user) {
  if (user == null) return false;
  final r = user['role']?.toString().trim().toLowerCase() ?? '';
  return r.isNotEmpty && r != 'member';
}

/// True when [raw] looks like a Prisma `LmsInstructor.id` (cuid), not a display name or email.
bool looksLikeLmsInstructorRecordId(String? raw) {
  final id = raw?.trim() ?? '';
  if (id.length < 20 || id.length > 36) return false;
  if (id.contains('@') || id.contains(' ') || id.contains('/')) return false;
  return RegExp(r'^[a-z0-9]+$').hasMatch(id);
}
