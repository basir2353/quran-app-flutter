import 'dart:convert';

/// Locally saved Sadaqa beneficiary set (device only).
class SadaqaRecipientGroup {
  const SadaqaRecipientGroup({
    required this.id,
    required this.name,
    required this.recipients,
    required this.createdAtMs,
  });

  final String id;
  final String name;
  final List<Map<String, dynamic>> recipients;
  final int createdAtMs;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'recipients': recipients,
    'createdAtMs': createdAtMs,
  };

  factory SadaqaRecipientGroup.fromJson(Map<String, dynamic> j) {
    final rec = j['recipients'];
    return SadaqaRecipientGroup(
      id: j['id'] as String? ?? '',
      name: j['name'] as String? ?? 'Group',
      recipients: rec is List
          ? rec
                .map(
                  (e) => Map<String, dynamic>.from(e as Map<dynamic, dynamic>),
                )
                .toList()
          : [],
      createdAtMs: (j['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

List<Map<String, dynamic>> mergeRecipientsWithApi(
  List<Map<String, dynamic>> stored,
  List<Map<String, dynamic>> apiRecipients,
) {
  final byId = <String, Map<String, dynamic>>{};
  for (final r in apiRecipients) {
    final id = r['id']?.toString();
    if (id != null && id.isNotEmpty) {
      byId[id] = Map<String, dynamic>.from(r);
    }
  }
  return stored.map((s) {
    final id = s['id']?.toString();
    if (id != null && byId.containsKey(id)) {
      return Map<String, dynamic>.from(byId[id]!);
    }
    return Map<String, dynamic>.from(s);
  }).toList();
}

String encodeRecipientsForExtra(List<Map<String, dynamic>> list) {
  return jsonEncode(list.map((e) => Map<String, dynamic>.from(e)).toList());
}

List<Map<String, dynamic>>? decodeRecipientsFromExtra(dynamic raw) {
  if (raw == null) return null;
  if (raw is List) {
    return raw
        .map((e) => Map<String, dynamic>.from(e as Map<dynamic, dynamic>))
        .toList();
  }
  if (raw is String && raw.isNotEmpty) {
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Map<String, dynamic>.from(e as Map<dynamic, dynamic>))
          .toList();
    } catch (_) {
      return null;
    }
  }
  return null;
}
