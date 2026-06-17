import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:quran_app/features/quran_learning/presentation/providers/quran_learning_session_provider.dart';

/// Pick camera/gallery, upload to [POST /api/user/profile-photo], refresh [quranLearningUserProvider].
Future<void> pickAndUploadQuranLearningProfilePhoto(
  BuildContext context,
  WidgetRef ref,
) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Camera'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return;

  final picker = ImagePicker();
  final x = await picker.pickImage(
    source: source,
    maxWidth: 1200,
    imageQuality: 88,
  );
  if (x == null || !context.mounted) return;

  final path = x.path;
  if (path.isEmpty) return;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const PopScope(
      canPop: false,
      child: Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Uploading photo…'),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  try {
    final auth = ref.read(quranLearningAuthServiceProvider);
    await auth.ensureAuthTokenOnDio();
    await auth.uploadProfilePhoto(path);
    ref.invalidate(quranLearningUserProvider);
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile photo updated.')));
    }
  } on DioException catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      final data = e.response?.data;
      final msg = data is Map ? data['error']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg ?? 'Could not upload photo. Try again.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not upload photo. Try again.')),
      );
    }
  }
}
