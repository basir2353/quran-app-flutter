import 'package:flutter/material.dart';

/// Header circle avatar for Quran Learning (student / teacher): optional network [profilePhotoUrl], tap hint.
class QuranLearningHeaderProfileAvatar extends StatelessWidget {
  const QuranLearningHeaderProfileAvatar({
    super.key,
    required this.initial,
    this.profilePhotoUrl,
    required this.primary,
    required this.primarySoft,
    required this.onTap,
    this.radius = 20,
    this.tooltip,
    this.showEditHint = true,
  });

  final String initial;
  final String? profilePhotoUrl;
  final Color primary;
  final Color primarySoft;
  final VoidCallback onTap;
  final double radius;
  final String? tooltip;

  /// Small camera badge so users discover they can change the photo.
  final bool showEditHint;

  @override
  Widget build(BuildContext context) {
    final letter = initial.isNotEmpty ? initial[0].toUpperCase() : '?';
    final url = profilePhotoUrl?.trim();
    final hasPhoto = url != null && url.isNotEmpty;
    final imageUrl = url ?? '';

    return Tooltip(
      message: tooltip ?? 'Profile photo',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: radius * 2 + 4,
            height: radius * 2 + 4,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Center(
                    child: CircleAvatar(
                      radius: radius,
                      backgroundColor: primarySoft,
                      backgroundImage: hasPhoto ? NetworkImage(imageUrl) : null,
                      child: hasPhoto
                          ? null
                          : Text(
                              letter,
                              style: TextStyle(
                                color: primary,
                                fontWeight: FontWeight.w800,
                                fontSize: radius >= 19 ? 18 : 14,
                              ),
                            ),
                    ),
                  ),
                ),
                if (showEditHint)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.edit_rounded,
                        size: radius >= 19 ? 11 : 9,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
