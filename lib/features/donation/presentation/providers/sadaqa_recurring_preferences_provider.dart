import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'sadaqa_recurring_prefs_v1';

/// Local preferences for Sadaqa recurring cards (no server billing API yet).
class SadaqaRecurringPrefsState {
  const SadaqaRecurringPrefsState({
    required this.cancelledKeys,
    required this.cycleOverrides,
  });

  final Set<String> cancelledKeys;

  /// Plan key -> `daily` | `weekly` | `monthly` (display / reminder in app only).
  final Map<String, String> cycleOverrides;

  static const empty = SadaqaRecurringPrefsState(
    cancelledKeys: {},
    cycleOverrides: {},
  );

  Map<String, dynamic> toJson() => {
    'cancelled': cancelledKeys.toList(),
    'cycles': cycleOverrides,
  };

  factory SadaqaRecurringPrefsState.fromJson(Map<String, dynamic> j) {
    final c = j['cancelled'];
    final cy = j['cycles'];
    return SadaqaRecurringPrefsState(
      cancelledKeys: c is List
          ? c.map((e) => e.toString()).where((s) => s.isNotEmpty).toSet()
          : {},
      cycleOverrides: cy is Map
          ? cy.map((k, v) => MapEntry(k.toString(), v.toString()))
          : {},
    );
  }
}

class SadaqaRecurringPreferencesNotifier
    extends StateNotifier<SadaqaRecurringPrefsState> {
  SadaqaRecurringPreferencesNotifier()
    : super(SadaqaRecurringPrefsState.empty) {
    _hydrateFuture = _load();
  }

  late final Future<void> _hydrateFuture;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      state = SadaqaRecurringPrefsState.empty;
      return;
    }
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      state = SadaqaRecurringPrefsState.fromJson(j);
    } catch (_) {
      state = SadaqaRecurringPrefsState.empty;
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(state.toJson()));
  }

  /// Hide this plan from "Active recurring" on this device.
  Future<void> cancelPlanLocal(String planKey) async {
    await _hydrateFuture;
    if (planKey.isEmpty) return;
    state = SadaqaRecurringPrefsState(
      cancelledKeys: {...state.cancelledKeys, planKey},
      cycleOverrides: Map<String, String>.from(state.cycleOverrides)
        ..remove(planKey),
    );
    await _persist();
  }

  /// Remember preferred frequency label in the app (does not change payment processor).
  Future<void> setCycleOverrideLocal(String planKey, String cycle) async {
    await _hydrateFuture;
    if (planKey.isEmpty) return;
    final normalized = cycle.trim().toLowerCase();
    if (normalized != 'daily' &&
        normalized != 'weekly' &&
        normalized != 'monthly') {
      return;
    }
    final m = Map<String, String>.from(state.cycleOverrides);
    m[planKey] = normalized;
    state = SadaqaRecurringPrefsState(
      cancelledKeys: state.cancelledKeys,
      cycleOverrides: m,
    );
    await _persist();
  }

  Future<void> clearCycleOverride(String planKey) async {
    await _hydrateFuture;
    if (planKey.isEmpty) return;
    if (!state.cycleOverrides.containsKey(planKey)) return;
    final m = Map<String, String>.from(state.cycleOverrides)..remove(planKey);
    state = SadaqaRecurringPrefsState(
      cancelledKeys: state.cancelledKeys,
      cycleOverrides: m,
    );
    await _persist();
  }
}

final sadaqaRecurringPreferencesProvider =
    StateNotifierProvider<
      SadaqaRecurringPreferencesNotifier,
      SadaqaRecurringPrefsState
    >((ref) => SadaqaRecurringPreferencesNotifier());
