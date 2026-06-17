/// Riverpod providers for the Hajj & Umrah feature.
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/hajj_draft_storage.dart';
import '../../data/hajj_service.dart';

// ─── Service ───────────────────────────────────────────────────────────────
final hajjServiceProvider = Provider<HajjService>((ref) => HajjService());

/// Default room options if the API is unreachable (matches typical seeded values).
const List<Map<String, dynamic>> kDefaultHajjRoomTypes = [
  {'name': 'Single', 'description': 'Private room for 1 person'},
  {'name': 'Double', 'description': 'Shared room for 2 people'},
  {'name': 'Triple', 'description': 'Shared room for 3 people'},
  {'name': 'Quad', 'description': 'Shared room for 4 people'},
  {'name': 'Shared', 'description': 'Shared accommodation'},
];

/// Active room types from `/api/hajj/room-types`, or [kDefaultHajjRoomTypes] on failure.
final hajjRoomTypesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      try {
        return await ref.watch(hajjServiceProvider).getRoomTypes();
      } catch (_) {
        return kDefaultHajjRoomTypes;
      }
    });

// ─── Packages ──────────────────────────────────────────────────────────────
final hajjPackagesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(hajjServiceProvider).getPackages();
    });

// ─── My applications ───────────────────────────────────────────────────────
final myHajjApplicationsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
      return ref.watch(hajjServiceProvider).getMyApplications();
    });

// ─── Single application detail ─────────────────────────────────────────────
final hajjApplicationDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) {
      return ref.watch(hajjServiceProvider).getApplicationDetail(id);
    });

// ─── Submit application notifier ──────────────────────────────────────────

class SubmitHajjState {
  const SubmitHajjState({
    this.isLoading = false,
    this.isSuccess = false,
    this.application,
    this.error,
    this.uploadingDocs = false,
  });
  final bool isLoading;
  final bool isSuccess;
  final Map<String, dynamic>? application;
  final String? error;
  final bool uploadingDocs;

  SubmitHajjState copyWith({
    bool? isLoading,
    bool? isSuccess,
    Map<String, dynamic>? application,
    String? error,
    bool? uploadingDocs,
  }) => SubmitHajjState(
    isLoading: isLoading ?? this.isLoading,
    isSuccess: isSuccess ?? this.isSuccess,
    application: application ?? this.application,
    error: error,
    uploadingDocs: uploadingDocs ?? this.uploadingDocs,
  );
}

class SubmitHajjNotifier extends StateNotifier<SubmitHajjState> {
  SubmitHajjNotifier(this._service) : super(const SubmitHajjState());
  final HajjService _service;

  Future<bool> submit({
    required HajjApplicationPayload payload,
    File? passportFile,
    File? idFrontFile,
    File? idBackFile,
    File? photoFile,
  }) async {
    state = const SubmitHajjState(isLoading: true);
    try {
      // Step 1: Submit the application form (no files yet)
      final app = await _service.submitApplication(payload);
      final applicationId = app['id'] as String;

      // Step 2: Upload documents one by one, linked to the new application
      final hasFiles =
          passportFile != null ||
          idFrontFile != null ||
          idBackFile != null ||
          photoFile != null;
      if (hasFiles) {
        state = state.copyWith(uploadingDocs: true);

        final uploads = <({File file, String type})>[];
        if (passportFile != null) {
          uploads.add((file: passportFile, type: 'passport_copy'));
        }
        if (idFrontFile != null) {
          uploads.add((file: idFrontFile, type: 'id_copy_front'));
        }
        if (idBackFile != null) {
          uploads.add((file: idBackFile, type: 'id_copy_back'));
        }
        if (photoFile != null) {
          uploads.add((file: photoFile, type: 'photo'));
        }

        for (final u in uploads) {
          try {
            await _service.uploadHajjDocument(u.file, applicationId, u.type);
          } catch (uploadErr) {
            debugPrint(
              '[HajjSubmit] doc upload failed (${u.type}): $uploadErr',
            );
          }
        }
        state = state.copyWith(uploadingDocs: false);
      }

      state = SubmitHajjState(isSuccess: true, application: app);
      return true;
    } catch (e) {
      state = SubmitHajjState(error: _extractError(e));
      return false;
    }
  }

  void reset() => state = const SubmitHajjState();

  String _extractError(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map) {
        final msg = data['error'] ?? data['message'];
        if (msg != null && msg.toString().isNotEmpty) return msg.toString();
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return 'Connection timed out. Please check your internet.';
      }
      if (e.type == DioExceptionType.connectionError) {
        return 'Cannot connect to server. Make sure the backend is running.';
      }
    }
    return e.toString().replaceAll('Exception:', '').trim();
  }
}

final submitHajjNotifierProvider =
    StateNotifierProvider.autoDispose<SubmitHajjNotifier, SubmitHajjState>((
      ref,
    ) {
      return SubmitHajjNotifier(ref.watch(hajjServiceProvider));
    });

/// Non-null when a locally saved Hajj/Umrah application draft exists (for landing / banners).
final hajjDraftSavedAtProvider = FutureProvider.autoDispose<DateTime?>((
  ref,
) async {
  return HajjDraftStorage.draftSavedAt();
});
