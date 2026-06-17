import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/widgets/tappable_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

class TasbeehScreen extends StatefulWidget {
  const TasbeehScreen({super.key});

  @override
  State<TasbeehScreen> createState() => _TasbeehScreenState();
}

class _TasbeehScreenState extends State<TasbeehScreen> {
  // Preset targets; null represents unlimited.
  final List<int?> _targets = [33, 34, 99, 100, 500, 1000, null];

  // Main adhkar phrases (Arabic only).
  final List<String> _adhkar = [
    'سُبْحَانَ ٱللَّٰهِ',
    'ٱلْحَمْدُ لِلَّٰهِ',
    'ٱللَّٰهُ أَكْبَرُ',
    'صَلَّى ٱللَّٰهُ عَلَيْهِ وَسَلَّمَ',
    'أَسْتَغْفِرُ ٱللَّٰهَ',
  ];

  // Arabic text for adhkar (same order as above).
  final List<String> _adhkarArabic = [
    'سُبْحَانَ ٱللَّٰهِ',
    'ٱلْحَمْدُ لِلَّٰهِ',
    'ٱللَّٰهُ أَكْبَرُ',
    'صَلَّى ٱللَّٰهُ عَلَيْهِ وَسَلَّمَ',
    'أَسْتَغْفِرُ ٱللَّٰهَ',
  ];

  static const int _builtInAdhkarCount = 5;

  int _selectedPresetIndex = 0;
  int _selectedDhikrIndex = 0;
  late List<int> _counts;

  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  static const _soundKey = 'tasbeeh_sound_enabled';
  static const _vibrationKey = 'tasbeeh_vibration_enabled';

  AudioPlayer? _player;

  int get _count => _counts[_selectedDhikrIndex];

  void _setCount(int value) {
    _counts[_selectedDhikrIndex] = value;
  }

  int? get _target => _targets[_selectedPresetIndex];

  @override
  void initState() {
    super.initState();
    _counts = List<int>.generate(_adhkar.length, (_) => 0);
    _loadPreferences();
    _initAudio();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _soundEnabled = prefs.getBool(_soundKey) ?? true;
      _vibrationEnabled = prefs.getBool(_vibrationKey) ?? true;
    });
  }

  Future<void> _initAudio() async {
    final player = AudioPlayer();
    try {
      await player.setAsset('assets/audio/taps.mp3');
      setState(() {
        _player = player;
      });
    } catch (_) {
      // Ignore asset load errors; sound will simply be disabled.
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  bool get _isCurrentDhikrCustom => _selectedDhikrIndex >= _builtInAdhkarCount;

  void _selectDhikr(int index) {
    setState(() {
      _selectedDhikrIndex = index;
    });
  }

  void _removeCurrentCustomDhikr() {
    if (!_isCurrentDhikrCustom) return;
    setState(() {
      final index = _selectedDhikrIndex;
      _adhkar.removeAt(index);
      _adhkarArabic.removeAt(index);
      _counts.removeAt(index);
      if (_selectedDhikrIndex >= _adhkar.length) {
        _selectedDhikrIndex = _adhkar.length - 1;
      }
      if (_selectedDhikrIndex < 0) _selectedDhikrIndex = 0;
    });
  }

  void _selectPreset(int index) {
    setState(() {
      _selectedPresetIndex = index;
      _setCount(0);
    });
  }

  Future<void> _increment() async {
    // Short sound and vibration on every tap (if enabled and supported).
    if (_soundEnabled && _player != null) {
      _player!.seek(Duration.zero);
      _player!.play();
    }
    if (_vibrationEnabled && await Vibration.hasVibrator()) {
      Vibration.vibrate(duration: 60, amplitude: 120);
    }

    final target = _target;

    if (target == null) {
      setState(() {
        _setCount(_count + 1);
      });
      return;
    }

    if (_count < target) {
      setState(() {
        _setCount(_count + 1);
      });

      if (_count == target) {
        // Stronger, longer vibration on target completion (if enabled and supported).
        if (_vibrationEnabled && await Vibration.hasVibrator()) {
          if (await Vibration.hasCustomVibrationsSupport()) {
            // Pattern: long - pause - long.
            Vibration.vibrate(
              pattern: [0, 220, 120, 260],
              intensities: [170, 255],
            );
          } else {
            Vibration.vibrate(duration: 400);
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tasbeeh completed'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else {
      // Already reached target; give subtle feedback.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have reached the selected target'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _reset() {
    setState(() {
      _setCount(0);
    });
  }

  String _presetLabel(int index) {
    final value = _targets[index];
    if (value == null) {
      return 'Unlimited';
    }
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Select Dhikr',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildAdhkarChips(theme),
                    if (_isCurrentDhikrCustom) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _removeCurrentCustomDhikr,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                        label: const Text('Remove this dhikr'),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      'Select target',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildPresetChips(theme),
                    const SizedBox(height: 32),
                    _buildCounterArea(theme),
                    const SizedBox(height: 24),
                    _buildProgressInfo(theme),
                    const SizedBox(height: 32),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton.icon(
                        onPressed: _reset,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reset'),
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

  Widget _buildHeader(BuildContext context) {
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
            'Tasbeeh Counter',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          IconButtonWithEffect(
            onTap: () async {
              await context.push('/tasbeeh-settings');
              await _loadPreferences();
            },
            icon: Icons.more_vert_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildAdhkarChips(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...List.generate(_adhkar.length, (index) {
          final selected = index == _selectedDhikrIndex;
          final display = _adhkarArabic[index].isNotEmpty
              ? _adhkarArabic[index]
              : _adhkar[index];

          return ChoiceChip(
            label: Text(
              display,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            selected: selected,
            onSelected: (_) => _selectDhikr(index),
            labelStyle: theme.textTheme.bodyMedium?.copyWith(
              color: selected ? Colors.white : context.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            selectedColor: AppColors.primary,
            backgroundColor: context.surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected ? AppColors.primary : context.dividerColor,
              ),
            ),
          );
        }),
        ChoiceChip(
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add, size: 16),
              const SizedBox(width: 4),
              Text(
                'Custom',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          selected: false,
          onSelected: (_) => _showAddCustomDhikrDialog(theme),
          backgroundColor: context.surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: context.dividerColor),
          ),
        ),
      ],
    );
  }

  Future<void> _showAddCustomDhikrDialog(ThemeData theme) async {
    final arabicController = TextEditingController();

    final shouldAdd = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Custom Dhikr'),
          content: TextField(
            controller: arabicController,
            decoration: const InputDecoration(labelText: 'Dhikr (Arabic)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (shouldAdd != true) return;

    final arabic = arabicController.text.trim();
    if (arabic.isEmpty) return;

    setState(() {
      _adhkar.add(arabic);
      _adhkarArabic.add(arabic);
      _counts.add(0);
      _selectedDhikrIndex = _adhkar.length - 1;
    });
  }

  Widget _buildPresetChips(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(_targets.length, (index) {
        final selected = index == _selectedPresetIndex;
        final label = _presetLabel(index);

        return ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => _selectPreset(index),
          labelStyle: theme.textTheme.bodyMedium?.copyWith(
            color: selected ? Colors.white : context.textPrimary,
            fontWeight: FontWeight.w600,
          ),
          selectedColor: AppColors.primary,
          backgroundColor: context.surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: selected ? AppColors.primary : context.dividerColor,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildCounterArea(ThemeData theme) {
    final target = _target;
    final isCompleted = target != null && _count >= target;
    final displayDhikr = _adhkarArabic[_selectedDhikrIndex].isNotEmpty
        ? _adhkarArabic[_selectedDhikrIndex]
        : _adhkar[_selectedDhikrIndex];

    return Center(
      child: GestureDetector(
        onTap: () {
          _increment();
        },
        child: Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.9),
                AppColors.primary.withValues(alpha: 0.7),
              ],
              center: Alignment.topLeft,
              radius: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayDhikr,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Count',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$_count',
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isCompleted) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Completed',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressInfo(ThemeData theme) {
    final target = _target;

    if (target == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Mode: Unlimited',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: context.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap the circle to increase your tasbeeh count.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ],
      );
    }

    final progress = target == 0 ? 0.0 : (_count / target).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '$_count / $target',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: context.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: context.surfaceColor,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Tap the circle to reach your target.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }
}
