import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_app/features/donation/domain/sadaqa_recipient_group.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'sadaqa_recipient_groups_v1';

class SadaqaRecipientGroupsNotifier
    extends StateNotifier<List<SadaqaRecipientGroup>> {
  SadaqaRecipientGroupsNotifier() : super([]) {
    _hydrateFuture = _load();
  }

  /// Initial read from disk; [addGroup] / [removeGroup] await this so we never
  /// append to stale empty state or race a late [_load] against persisted data.
  late final Future<void> _hydrateFuture;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      state = [];
      return;
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      state = list
          .map(
            (e) => SadaqaRecipientGroup.fromJson(
              Map<String, dynamic>.from(e as Map<dynamic, dynamic>),
            ),
          )
          .toList();
    } catch (_) {
      state = [];
    }
  }

  Future<void> addGroup(
    String name,
    List<Map<String, dynamic>> recipients,
  ) async {
    await _hydrateFuture;
    final trimmed = name.trim();
    if (trimmed.isEmpty || recipients.isEmpty) return;
    final g = SadaqaRecipientGroup(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: trimmed,
      recipients: recipients.map((e) => Map<String, dynamic>.from(e)).toList(),
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    state = [...state, g];
    await _persist();
  }

  Future<void> removeGroup(String id) async {
    await _hydrateFuture;
    state = state.where((g) => g.id != id).toList();
    await _persist();
  }

  /// Update display name and/or member list (device-local).
  Future<void> updateGroup(
    String id, {
    String? name,
    List<Map<String, dynamic>>? recipients,
  }) async {
    await _hydrateFuture;
    final ix = state.indexWhere((g) => g.id == id);
    if (ix < 0) return;
    final old = state[ix];
    final resolvedName = name != null ? name.trim() : old.name;
    if (resolvedName.isEmpty) return;
    final resolvedRecipients = recipients != null
        ? recipients.map((e) => Map<String, dynamic>.from(e)).toList()
        : old.recipients;
    if (resolvedRecipients.isEmpty) return;
    final updated = SadaqaRecipientGroup(
      id: old.id,
      name: resolvedName,
      recipients: resolvedRecipients,
      createdAtMs: old.createdAtMs,
    );
    state = [...state.sublist(0, ix), updated, ...state.sublist(ix + 1)];
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(state.map((g) => g.toJson()).toList()),
    );
  }
}

final sadaqaRecipientGroupsProvider =
    StateNotifierProvider<
      SadaqaRecipientGroupsNotifier,
      List<SadaqaRecipientGroup>
    >((ref) => SadaqaRecipientGroupsNotifier());
