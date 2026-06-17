import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/presentation/providers/khatmah_providers.dart';

class KhatmahReminderScreen extends ConsumerStatefulWidget {
  final int durationDays;
  final int pagesPerDay;

  const KhatmahReminderScreen({
    super.key,
    required this.durationDays,
    required this.pagesPerDay,
  });

  @override
  ConsumerState<KhatmahReminderScreen> createState() =>
      _KhatmahReminderScreenState();
}

class _KhatmahReminderScreenState extends ConsumerState<KhatmahReminderScreen> {
  final List<TimeOfDay> _reminders = [const TimeOfDay(hour: 8, minute: 0)];
  bool _isCreating = false;

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  String _formatTimeForStorage(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _pickTime(int index) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminders[index],
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: ColorScheme.light(primary: context.primaryColor),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _reminders[index] = picked;
      });
    }
  }

  void _addReminder() {
    setState(() {
      _reminders.add(const TimeOfDay(hour: 12, minute: 0));
    });
  }

  void _removeReminder(int index) {
    if (_reminders.length > 1) {
      setState(() {
        _reminders.removeAt(index);
      });
    }
  }

  Future<void> _testNotificationInOneMinute() async {
    try {
      await ref
          .read(khatmahNotificationServiceProvider)
          .scheduleTestInOneMinute();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Test alarm set. You should get a notification in 1 minute.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Test failed: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _startKhatmah({List<String>? reminderOverride}) async {
    if (_isCreating) return;
    setState(() => _isCreating = true);

    final reminders =
        reminderOverride ?? _reminders.map(_formatTimeForStorage).toList();

    final success = await ref
        .read(khatmahNotifierProvider.notifier)
        .create(
          durationDays: widget.durationDays,
          pagesPerDay: widget.pagesPerDay,
          reminderTimes: reminders,
        );

    if (!mounted) return;
    setState(() => _isCreating = false);

    if (success) {
      context.go('/khatmah');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to create khatmah. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        foregroundColor: context.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Quran Tabsera'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    Text(
                      'Set Reminders',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'When should we remind you to read?',
                      style: TextStyle(
                        fontSize: 15,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 32),
                    ..._reminders.asMap().entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ReminderTile(
                          time: _formatTime(entry.value),
                          onTap: () => _pickTime(entry.key),
                          onRemove: _reminders.length > 1
                              ? () => _removeReminder(entry.key)
                              : null,
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _addReminder,
                      icon: Icon(
                        Icons.add_circle_outline,
                        color: context.primaryColor,
                      ),
                      label: Text(
                        'Add Reminder',
                        style: TextStyle(color: context.primaryColor),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.dividerColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                        minimumSize: const Size(double.infinity, 50),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () => _startKhatmah(reminderOverride: []),
                      child: Text(
                        'Skip reminders',
                        style: TextStyle(
                          color: context.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Not getting reminders?',
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: _testNotificationInOneMinute,
                      icon: Icon(
                        Icons.notifications_active_rounded,
                        size: 18,
                        color: context.primaryColor,
                      ),
                      label: Text(
                        'Test notification in 1 minute',
                        style: TextStyle(
                          color: context.primaryColor,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _buildStartButton(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStartButton(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: _isCreating ? null : () => _startKhatmah(),
          style: ElevatedButton.styleFrom(
            backgroundColor: context.primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: _isCreating
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text(
                  'Start Khatmah',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
        ),
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  final String time;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const _ReminderTile({required this.time, required this.onTap, this.onRemove});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.dividerColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.055),
              blurRadius: 24,
              offset: const Offset(0, 10),
              spreadRadius: -10,
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              Icons.access_time_rounded,
              color: context.textSecondary,
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                time,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ),
            if (onRemove != null)
              IconButton(
                onPressed: onRemove,
                icon: Icon(
                  Icons.close_rounded,
                  color: context.textSecondary,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
