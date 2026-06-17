import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';

/// Opens Google Maps (device app if installed, else browser) with search "mosques",
/// then returns to home so when user backs from Maps they see home.
class MasjidFinderScreen extends ConsumerStatefulWidget {
  const MasjidFinderScreen({super.key});

  @override
  ConsumerState<MasjidFinderScreen> createState() => _MasjidFinderScreenState();
}

class _MasjidFinderScreenState extends ConsumerState<MasjidFinderScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openMaps());
  }

  Future<void> _openMaps() async {
    await ref.read(locationPositionProvider.notifier).requestLocation();
    final position = ref.read(locationPositionProvider).valueOrNull;

    const search = 'mosques';
    final String url = position != null
        ? 'https://www.google.com/maps/search/$search/@${position.latitude},${position.longitude},14z'
        : 'https://www.google.com/maps/search/$search';

    final uri = Uri.parse(url);

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not open Maps';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: _loading
            ? Center(
                child: Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(24),
                  decoration: _masjidCardDecoration(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: AppColors.bgSubtle,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(
                          Icons.mosque_outlined,
                          color: AppColors.primary,
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const CircularProgressIndicator(
                        color: AppColors.primary,
                        strokeWidth: 2.6,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Opening Maps...',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: context.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Finding nearby masjids with your current location.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: _masjidCardDecoration(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 64,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _error!,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: context.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please try again or open Maps manually.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: context.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        TextButton(
                          onPressed: () => context.pop(),
                          child: const Text('Back'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

BoxDecoration _masjidCardDecoration() {
  return BoxDecoration(
    color: AppColors.bgSurface,
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: AppColors.goldFaint),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.055),
        blurRadius: 24,
        offset: const Offset(0, 10),
        spreadRadius: -10,
      ),
    ],
  );
}
