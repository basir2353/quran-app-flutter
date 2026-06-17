import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TasbeehSettingsScreen extends StatefulWidget {
  const TasbeehSettingsScreen({super.key});

  @override
  State<TasbeehSettingsScreen> createState() => _TasbeehSettingsScreenState();
}

class _TasbeehSettingsScreenState extends State<TasbeehSettingsScreen> {
  static const _soundKey = 'tasbeeh_sound_enabled';
  static const _vibrationKey = 'tasbeeh_vibration_enabled';

  bool _soundEnabled = true;
  bool _vibrationEnabled = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _soundEnabled = prefs.getBool(_soundKey) ?? true;
      _vibrationEnabled = prefs.getBool(_vibrationKey) ?? true;
      _loading = false;
    });
  }

  Future<void> _updateSound(bool value) async {
    setState(() => _soundEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundKey, value);
  }

  Future<void> _updateVibration(bool value) async {
    setState(() => _vibrationEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_vibrationKey, value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, theme),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tasbeeh Settings',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 16),
                          CardWithEffect(
                            onTap: () => _updateSound(!_soundEnabled),
                            padding: const EdgeInsets.all(16),
                            backgroundColor: context.surfaceColor,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Sound on tap',
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                                Switch.adaptive(
                                  value: _soundEnabled,
                                  onChanged: _updateSound,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          CardWithEffect(
                            onTap: () => _updateVibration(!_vibrationEnabled),
                            padding: const EdgeInsets.all(16),
                            backgroundColor: context.surfaceColor,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Vibration',
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                                Switch.adaptive(
                                  value: _vibrationEnabled,
                                  onChanged: _updateVibration,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButtonWithEffect(
            onTap: () => context.pop(),
            icon: Icons.arrow_back_ios_new_rounded,
          ),
          Text(
            'Tasbeeh Settings',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}
