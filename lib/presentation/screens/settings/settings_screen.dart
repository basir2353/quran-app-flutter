import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/config/injection.dart';
import 'package:quran_app/core/services/chat_notification_service.dart';
import 'package:quran_app/core/services/device_notification_service.dart';
import 'package:quran_app/core/services/adhan_notification_service.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_spacing.dart';
import 'package:quran_app/core/utils/responsive.dart';
import 'package:quran_app/core/widgets/responsive_scaffold.dart';
import 'package:quran_app/core/theme/app_text_styles.dart';
import 'package:quran_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:quran_app/presentation/providers/api_providers.dart';
import 'package:quran_app/presentation/providers/audio_download_providers.dart';
import 'package:quran_app/presentation/providers/audio_playback_providers.dart';
import 'package:quran_app/presentation/providers/qiblah_providers.dart';
import 'package:quran_app/presentation/providers/settings_providers.dart';
import 'package:quran_app/presentation/screens/main_shell/main_shell_tab_provider.dart';
import 'package:quran_app/features/support/user_support_chat_screen.dart';

Future<void> _confirmAndLogout(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Sign out'),
      content: const Text(
        'You will need to sign in again to sync your account and use member features.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await ref.read(authServiceProvider).logout();
    await sl<ChatNotificationService>().stop();
    await sl<DeviceNotificationService>().onUserLoggedOut();
    ref.invalidate(authTokenProvider);
    ref.invalidate(authUserProvider);
    ref.invalidate(isLoggedInProvider);
    ref.invalidate(profileCompletedProvider);
    ref.invalidate(kycStatusStringProvider);
    ref.invalidate(shouldShowCompleteProfilePromptProvider);
    ref.read(mainShellTabIndexProvider.notifier).state = 0;
    if (context.mounted) {
      context.go('/login');
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not sign out. ${e.toString()}')),
      );
    }
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final fontSize = ref.watch(fontSizeProvider);
    final arabicFontKey = ref.watch(arabicFontProvider);
    final translationEnabled = ref.watch(translationEnabledProvider);
    final adhanNotificationsEnabled = ref.watch(
      adhanNotificationsEnabledProvider,
    );
    final translationLanguageId = ref.watch(translationLanguageProvider);
    final selectedReciterId = ref.watch(selectedAudioReciterProvider);
    final selectedReciterAsync = ref.watch(selectedReciterProvider);
    final downloadedSurahsAsync = ref.watch(
      downloadedSurahsProvider(selectedReciterId),
    );
    final totalSizeAsync = ref.watch(totalDownloadedSizeProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 52,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: context.textPrimary,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: AppColors.goldDark,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Settings',
          style: AppTextStyles.title(color: context.textPrimary).copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? [
                          Colors.black.withValues(alpha: 0.32),
                          Colors.black.withValues(alpha: 0.06),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.78),
                          Colors.white.withValues(alpha: 0.22),
                        ],
                ),
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? AppColors.dividerDark : AppColors.goldFaint,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor),
        child: ResponsiveBody(
          padding: EdgeInsets.zero,
          child: ListView(
            padding: EdgeInsets.only(
              left: context.responsive.horizontalPadding,
              right: context.responsive.horizontalPadding,
              bottom: 100,
            ),
            children: [
            _buildSectionHeader(context, 'Appearance'),
            _buildSettingsTile(
              context: context,
              icon: Icons.brightness_6,
              title: 'Theme',
              subtitle: _getThemeModeText(themeMode),
              onTap: () => _showThemeDialog(context, ref),
            ),
            _buildSliderTile(
              context: context,
              icon: Icons.format_size,
              title: 'Arabic Font Size',
              subtitle: '${fontSize.toInt()} pt',
              value: fontSize,
              min: 16,
              max: 48,
              onChanged: (value) {
                ref.read(fontSizeProvider.notifier).setFontSize(value);
              },
            ),
            _buildSettingsTile(
              context: context,
              icon: Icons.font_download,
              title: 'Quran Font',
              subtitle: _getArabicFontText(arabicFontKey),
              onTap: () => _showArabicFontDialog(context, ref),
            ),
            _buildDivider(context),

            _buildSectionHeader(context, 'Reading'),
            _buildSwitchTile(
              context: context,
              icon: Icons.translate,
              title: 'Show Translation',
              subtitle: 'Display translation below Arabic',
              value: translationEnabled,
              onChanged: (value) {
                ref.read(translationEnabledProvider.notifier).setEnabled(value);
              },
            ),
            _buildSettingsTile(
              context: context,
              icon: Icons.language,
              title: 'Translation Language',
              subtitle: _getTranslationLanguageText(translationLanguageId),
              onTap: () => _showTranslationLanguageDialog(context, ref),
            ),
            _buildDivider(context),

            _buildSectionHeader(context, 'Prayer'),
            _buildSwitchTile(
              context: context,
              icon: Icons.notifications_active_rounded,
              title: 'Adhan notifications',
              subtitle: 'Daily prayer time reminders',
              value: adhanNotificationsEnabled,
              onChanged: (value) async {
                final ok = await ref
                    .read(adhanNotificationsEnabledProvider.notifier)
                    .setEnabled(value);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Please allow Notifications and Alarms & reminders for Adhan to work.',
                      ),
                    ),
                  );
                }
                if (ok && value && context.mounted) {
                  ref.read(locationPositionProvider.notifier).requestLocation();
                  _showOemOptimizationIfNeeded(context, ref);
                }
                ref.invalidate(adhanDebugStatusProvider);
              },
            ),
            _buildDivider(context),

            _buildSectionHeader(context, 'Audio'),
            selectedReciterAsync.when(
              data: (reciter) => _buildSettingsTile(
                context: context,
                icon: Icons.record_voice_over,
                title: 'Reciter',
                subtitle: reciter?.reciterName ?? 'Select a reciter',
                onTap: () => _showReciterDialog(context, ref),
              ),
              loading: () => _buildSettingsTile(
                context: context,
                icon: Icons.record_voice_over,
                title: 'Reciter',
                subtitle: 'Loading...',
                onTap: null,
              ),
              error: (e, s) => _buildSettingsTile(
                context: context,
                icon: Icons.record_voice_over,
                title: 'Reciter',
                subtitle: 'Error loading reciter',
                onTap: () => _showReciterDialog(context, ref),
              ),
            ),
            _buildDivider(context),

            _buildSectionHeader(context, 'Downloads & Storage'),
            _buildDownloadsTile(
              context,
              ref,
              downloadedSurahsAsync,
              totalSizeAsync,
            ),
            _buildSettingsTile(
              context: context,
              icon: Icons.delete_outline,
              title: 'Clear Cache',
              subtitle: 'Free up storage space',
              onTap: () => _showClearCacheDialog(context, ref),
              showArrow: false,
            ),
            _buildDivider(context),

            _buildSectionHeader(context, 'Account'),
            ...ref
                .watch(isLoggedInProvider)
                .when(
                  data: (loggedIn) => [
                    if (loggedIn) ...[
                      _buildSettingsTile(
                        context: context,
                        icon: Icons.person_outline,
                        title: 'Complete profile',
                        subtitle: 'Update your profile',
                        onTap: () => context.push('/profile-completion'),
                      ),
                      _buildSettingsTile(
                        context: context,
                        icon: Icons.badge_outlined,
                        title: 'KYC status',
                        subtitle: 'View or submit KYC',
                        onTap: () => context.push('/kyc/status'),
                      ),
                      _buildSettingsTile(
                        context: context,
                        icon: Icons.support_agent_rounded,
                        title: 'Help & Support',
                        subtitle: 'Chat with our support team',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const UserSupportChatScreen(),
                          ),
                        ),
                      ),
                      _buildSettingsTile(
                        context: context,
                        icon: Icons.logout,
                        title: 'Log out',
                        subtitle: 'Sign out of your account',
                        onTap: () => _confirmAndLogout(context, ref),
                      ),
                    ] else ...[
                      _buildSettingsTile(
                        context: context,
                        icon: Icons.login,
                        title: 'Log in',
                        subtitle: 'Sign in to sync and unlock features',
                        onTap: () => context.push('/login'),
                      ),
                    ],
                  ],
                  loading: () => [const SizedBox.shrink()],
                  error: (error, stackTrace) => [const SizedBox.shrink()],
                ),
            _buildDivider(context),

            _buildSectionHeader(context, 'About'),
            _buildSettingsTile(
              context: context,
              icon: Icons.info_outline,
              title: 'About Quran App',
              subtitle: 'Version 1.0.0',
              onTap: () => context.push('/about'),
            ),
            const SizedBox(height: 20),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 22, AppSpacing.md, 8),
      child: Text(
        title.toUpperCase(),
        style: AppTextStyles.overline(color: AppColors.goldDark).copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Divider(
        height: 1,
        thickness: 1,
        color: AppColors.goldDark.withValues(
          alpha: context.isDark ? 0.12 : 0.10,
        ),
      ),
    );
  }

  Widget _settingsLeadingIcon(IconData icon) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: AppColors.goldPrimary.withValues(alpha: 0.09),
      ),
      child: Icon(icon, color: AppColors.goldPrimary, size: 21),
    );
  }

  Widget _buildSettingsTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool showArrow = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 5,
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          tileColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.05)
              : AppColors.bgSurface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: _settingsLeadingIcon(icon),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              letterSpacing: -0.15,
              color: context.textPrimary,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitle,
              style: TextStyle(
                color: context.textSecondary,
                fontSize: 12.5,
                height: 1.25,
              ),
            ),
          ),
          trailing: showArrow
              ? Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppColors.goldPrimary.withValues(alpha: 0.85),
                )
              : null,
          onTap: onTap,
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 5,
      ),
      child: Material(
        color: Colors.transparent,
        child: SwitchListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          tileColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.05)
              : AppColors.bgSurface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 2,
          ),
          secondary: _settingsLeadingIcon(icon),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              letterSpacing: -0.15,
              color: context.textPrimary,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitle,
              style: TextStyle(
                color: context.textSecondary,
                fontSize: 12.5,
                height: 1.25,
              ),
            ),
          ),
          value: value,
          onChanged: onChanged,
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return Colors.white;
            }
            return context.isDark ? Colors.grey.shade500 : Colors.grey.shade100;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.goldPrimary;
            }
            return context.isDark ? Colors.grey.shade800 : Colors.grey.shade400;
          }),
          trackOutlineColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.goldPrimary.withValues(alpha: 0.35);
            }
            return (context.isDark
                    ? Colors.grey.shade600
                    : Colors.grey.shade500)
                .withValues(alpha: 0.45);
          }),
        ),
      ),
    );
  }

  Widget _buildSliderTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, AppSpacing.md, 10),
      child: Material(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.05)
            : AppColors.bgSurface,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              _settingsLeadingIcon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        letterSpacing: -0.15,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 12.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 128,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.goldDeep,
                    inactiveTrackColor: AppColors.goldFaint.withValues(
                      alpha: 0.55,
                    ),
                    thumbColor: AppColors.goldDark,
                    overlayColor: AppColors.goldPrimary.withValues(alpha: 0.14),
                  ),
                  child: Slider(
                    value: value,
                    min: min,
                    max: max,
                    divisions: ((max - min) ~/ 2),
                    onChanged: onChanged,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDownloadsTile(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<int>> downloadedSurahsAsync,
    AsyncValue<int> totalSizeAsync,
  ) {
    final downloadCount = downloadedSurahsAsync.valueOrNull?.length ?? 0;
    final totalSize = totalSizeAsync.valueOrNull ?? 0;

    String subtitle;
    if (downloadCount == 0) {
      subtitle = 'No downloaded audio';
    } else {
      subtitle =
          '$downloadCount ${downloadCount == 1 ? 'surah' : 'surahs'} • ${_formatFileSize(totalSize)}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          tileColor: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.white.withValues(alpha: 0.48),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                _settingsLeadingIcon(Icons.download_done_rounded),
                if (downloadCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppColors.goldDeep,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          downloadCount > 9 ? '9+' : '$downloadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          title: Text(
            'Manage Downloads',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              letterSpacing: -0.15,
              color: context.textPrimary,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitle,
              style: TextStyle(
                color: context.textSecondary,
                fontSize: 12.5,
                height: 1.25,
              ),
            ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 22,
            color: AppColors.goldDeep.withValues(alpha: 0.85),
          ),
          onTap: () => context.push('/downloads'),
        ),
      ),
    );
  }

  String _getThemeModeText(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System Default';
    }
  }

  String _getArabicFontText(String key) {
    switch (key) {
      case 'kfgqpc':
        return 'KFGQPC Uthmanic (Default)';
      case 'amiri':
        return 'Amiri';
      default:
        return 'KFGQPC Uthmanic (Default)';
    }
  }

  String _getTranslationLanguageText(int translationId) {
    switch (translationId) {
      case 20:
        return 'English (Saheeh International)';
      case 87:
        return 'Amharic (Sadiq and Sani)';
      case 46:
        return 'Somali (Mahmud Muhammad Abduh)';
      case 111:
        return 'Oromo (Ghali Apapur Apaghuna)';
      default:
        return 'English (Saheeh International)';
    }
  }

  void _showTranslationLanguageDialog(BuildContext context, WidgetRef ref) {
    final currentId = ref.read(translationLanguageProvider);
    showModalBottomSheet(
      context: context,
      constraints: BoxConstraints(maxWidth: context.responsive.sheetMaxWidth),
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Choose Translation Language',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _buildArabicFontOption(
              context: context,
              title: 'English (Saheeh International)',
              isSelected: currentId == 20,
              onTap: () {
                ref
                    .read(translationLanguageProvider.notifier)
                    .setTranslationId(20);
                Navigator.pop(context);
              },
            ),
            _buildArabicFontOption(
              context: context,
              title: 'Amharic (Sadiq and Sani)',
              isSelected: currentId == 87,
              onTap: () {
                ref
                    .read(translationLanguageProvider.notifier)
                    .setTranslationId(87);
                Navigator.pop(context);
              },
            ),
            _buildArabicFontOption(
              context: context,
              title: 'Somali (Mahmud Muhammad Abduh)',
              isSelected: currentId == 46,
              onTap: () {
                ref
                    .read(translationLanguageProvider.notifier)
                    .setTranslationId(46);
                Navigator.pop(context);
              },
            ),
            _buildArabicFontOption(
              context: context,
              title: 'Oromo (Ghali Apapur Apaghuna)',
              isSelected: currentId == 111,
              onTap: () {
                ref
                    .read(translationLanguageProvider.notifier)
                    .setTranslationId(111);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showArabicFontDialog(BuildContext context, WidgetRef ref) {
    final currentKey = ref.read(arabicFontProvider);
    showModalBottomSheet(
      context: context,
      constraints: BoxConstraints(maxWidth: context.responsive.sheetMaxWidth),
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Choose Quran Font',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _buildArabicFontOption(
              context: context,
              title: 'KFGQPC Uthmanic (Default)',
              isSelected: currentKey == 'kfgqpc',
              onTap: () {
                ref.read(arabicFontProvider.notifier).setFont('kfgqpc');
                Navigator.pop(context);
              },
            ),
            _buildArabicFontOption(
              context: context,
              title: 'Amiri',
              isSelected: currentKey == 'amiri',
              onTap: () {
                ref.read(arabicFontProvider.notifier).setFont('amiri');
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildArabicFontOption({
    required BuildContext context,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.1)
              : context.backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : context.dividerColor,
          ),
        ),
        child: Icon(
          Icons.font_download,
          color: isSelected ? AppColors.primary : context.textSecondary,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          color: isSelected ? AppColors.primary : context.textPrimary,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: AppColors.primary)
          : null,
      onTap: onTap,
    );
  }

  void _showThemeDialog(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.read(themeModeProvider);

    showModalBottomSheet(
      context: context,
      constraints: BoxConstraints(maxWidth: context.responsive.sheetMaxWidth),
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Choose Theme',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _buildThemeOption(
              context: context,
              icon: Icons.brightness_5,
              title: 'Light',
              isSelected: currentTheme == ThemeMode.light,
              onTap: () {
                ref.read(themeModeProvider.notifier).setTheme(ThemeMode.light);
                Navigator.pop(context);
              },
            ),
            _buildThemeOption(
              context: context,
              icon: Icons.brightness_2,
              title: 'Dark',
              isSelected: currentTheme == ThemeMode.dark,
              onTap: () {
                ref.read(themeModeProvider.notifier).setTheme(ThemeMode.dark);
                Navigator.pop(context);
              },
            ),
            _buildThemeOption(
              context: context,
              icon: Icons.brightness_auto,
              title: 'System Default',
              isSelected: currentTheme == ThemeMode.system,
              onTap: () {
                ref.read(themeModeProvider.notifier).setTheme(ThemeMode.system);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption({
    required BuildContext context,
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.1)
              : context.backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : context.dividerColor,
          ),
        ),
        child: Icon(
          icon,
          color: isSelected ? AppColors.primary : context.textSecondary,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          color: isSelected ? AppColors.primary : context.textPrimary,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: AppColors.primary)
          : null,
      onTap: onTap,
    );
  }

  void _showReciterDialog(BuildContext context, WidgetRef ref) {
    final recitersAsync = ref.read(recitersProvider);
    final selectedId = ref.read(selectedAudioReciterProvider);

    showModalBottomSheet(
      context: context,
      constraints: BoxConstraints(maxWidth: context.responsive.sheetMaxWidth),
      backgroundColor: context.surfaceColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Select Reciter',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: recitersAsync.when(
                data: (reciters) => ListView.builder(
                  itemCount: reciters.length,
                  itemBuilder: (context, index) {
                    final reciter = reciters[index];
                    final isSelected = selectedId == reciter.id;

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.1)
                              : context.backgroundColor,
                        ),
                        child: Icon(
                          Icons.person,
                          color: isSelected
                              ? AppColors.primary
                              : context.textSecondary,
                        ),
                      ),
                      title: Text(
                        reciter.reciterName,
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isSelected
                              ? AppColors.primary
                              : context.textPrimary,
                        ),
                      ),
                      subtitle: reciter.style != null
                          ? Text(
                              reciter.style!,
                              style: TextStyle(color: context.textSecondary),
                            )
                          : null,
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () {
                        ref.read(selectedAudioReciterProvider.notifier).state =
                            reciter.id;
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 16),
                      Text('Failed to load reciters'),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(recitersProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showClearCacheDialog(BuildContext context, WidgetRef ref) {
    final totalSizeAsync = ref.read(totalDownloadedSizeProvider);
    final totalSize = totalSizeAsync.valueOrNull ?? 0;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Cache'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This will remove:'),
            const SizedBox(height: 12),
            _buildCacheItem(
              Icons.music_note,
              'Downloaded audio files',
              _formatFileSize(totalSize),
            ),
            const SizedBox(height: 8),
            _buildCacheItem(Icons.image, 'Cached images', '~0 MB'),
            const SizedBox(height: 16),
            Text(
              'Are you sure you want to clear all cached data?',
              style: TextStyle(color: context.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);

              // Clear audio downloads
              final downloadService = ref.read(audioDownloadServiceProvider);
              await downloadService.deleteAllDownloads();

              // Invalidate providers
              final reciterId = ref.read(selectedAudioReciterProvider);
              ref.invalidate(downloadedSurahsProvider(reciterId));
              ref.invalidate(totalDownloadedSizeProvider);

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cache cleared successfully')),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  Widget _buildCacheItem(IconData icon, String title, String size) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(title)),
        Text(size, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  void _showOemOptimizationIfNeeded(BuildContext context, WidgetRef ref) async {
    final service = ref.read(adhanNotificationServiceProvider);
    final needsOem = await service.needsOemOptimization();
    if (!needsOem || !context.mounted) return;

    final batteryOptimized = await service.isBatteryOptimized();
    if (!batteryOptimized && !context.mounted) return;

    if (!batteryOptimized) return;

    showModalBottomSheet(
      context: context,
      constraints: BoxConstraints(maxWidth: context.responsive.sheetMaxWidth),
      backgroundColor: context.surfaceColor,
      isScrollControlled: true,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _OemOptimizationSheet(service: service),
    );
  }
}

class _OemOptimizationSheet extends StatefulWidget {
  const _OemOptimizationSheet({required this.service});
  final AdhanNotificationService service;

  @override
  State<_OemOptimizationSheet> createState() => _OemOptimizationSheetState();
}

class _OemOptimizationSheetState extends State<_OemOptimizationSheet>
    with WidgetsBindingObserver {
  bool _batteryDone = false;
  bool _autostartDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _recheckBattery();
    }
  }

  Future<void> _recheckBattery() async {
    final optimized = await widget.service.isBatteryOptimized();
    if (mounted) {
      setState(() {
        _batteryDone = !optimized;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Setup for Reliable Adhan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Your device needs these settings for Adhan notifications to work reliably, even when the app is closed.',
            style: TextStyle(color: context.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 20),
          _buildStep(
            context,
            step: 1,
            title: 'Disable Battery Optimization',
            subtitle: 'Prevents the system from killing Adhan alarms',
            done: _batteryDone,
            onTap: () async {
              await widget.service.requestBatteryOptimization();
            },
          ),
          const SizedBox(height: 12),
          _buildStep(
            context,
            step: 2,
            title: 'Enable Autostart',
            subtitle: 'Allows the app to run in the background',
            done: _autostartDone,
            onTap: () async {
              await widget.service.openAutoStartSettings();
              if (mounted) {
                setState(() => _autostartDone = true);
              }
            },
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Done', style: TextStyle(fontSize: 16)),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildStep(
    BuildContext context, {
    required int step,
    required String title,
    required String subtitle,
    required bool done,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: done ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(
            color: done ? AppColors.primary : context.dividerColor,
          ),
          borderRadius: BorderRadius.circular(12),
          color: done ? AppColors.primary.withValues(alpha: 0.05) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: done ? AppColors.primary : context.dividerColor,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: done
                    ? const Icon(Icons.check, color: Colors.white, size: 18)
                    : Text(
                        '$step',
                        style: TextStyle(
                          color: context.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: context.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (!done)
              Icon(Icons.open_in_new, color: context.textSecondary, size: 18),
          ],
        ),
      ),
    );
  }
}
