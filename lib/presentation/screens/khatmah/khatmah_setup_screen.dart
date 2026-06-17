import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/domain/entities/khatmah.dart';

class KhatmahSetupScreen extends StatefulWidget {
  const KhatmahSetupScreen({super.key});

  @override
  State<KhatmahSetupScreen> createState() => _KhatmahSetupScreenState();
}

class _KhatmahSetupScreenState extends State<KhatmahSetupScreen> {
  int _durationDays = 30;

  static const int _minDays = 7;
  static const int _maxDays = 365;

  int get _pagesPerDay => (Khatmah.totalPages / _durationDays).ceil();
  int get _juzPerDay => (_pagesPerDay / 20).floor();
  int get _maqraPerDay => (_pagesPerDay / 10).floor();

  void _incrementDays() {
    setState(() {
      _durationDays = min(_durationDays + 1, _maxDays);
    });
  }

  void _decrementDays() {
    setState(() {
      _durationDays = max(_durationDays - 1, _minDays);
    });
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
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 16),
                    Text(
                      'Khatmah Target',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'In how many days do you want to finish\nreading\nthe Quran?',
                      style: TextStyle(
                        fontSize: 15,
                        color: context.textSecondary,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 36),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Duration',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildDurationPicker(context),
                    const SizedBox(height: 32),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Daily Amount',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildDailyAmount(context),
                  ],
                ),
              ),
            ),
            _buildContinueButton(context),
          ],
        ),
      ),
    );
  }

  Widget _buildDurationPicker(BuildContext context) {
    return Row(
      children: [
        Expanded(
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
                Expanded(
                  child: Text(
                    '$_durationDays',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimary,
                    ),
                  ),
                ),
                Text(
                  'days',
                  style: TextStyle(fontSize: 16, color: context.textSecondary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        _CircleButton(
          icon: Icons.remove,
          onTap: _decrementDays,
          color: context.primaryColor,
        ),
        const SizedBox(width: 8),
        _CircleButton(
          icon: Icons.add,
          onTap: _incrementDays,
          color: context.primaryColor,
        ),
      ],
    );
  }

  Widget _buildDailyAmount(BuildContext context) {
    return Row(
      children: [
        _AmountCard(value: '$_juzPerDay', label: 'Juz', context: context),
        const SizedBox(width: 12),
        _AmountCard(value: '$_maqraPerDay', label: 'Maqra', context: context),
        const SizedBox(width: 12),
        _AmountCard(value: '$_pagesPerDay', label: 'Pages', context: context),
      ],
    );
  }

  Widget _buildContinueButton(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: () {
            context.push(
              '/khatmah/reminders',
              extra: {
                'durationDays': _durationDays,
                'pagesPerDay': _pagesPerDay,
              },
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: context.primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text(
            'Continue',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  const _CircleButton({
    required this.icon,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _AmountCard extends StatelessWidget {
  final String value;
  final String label;
  final BuildContext context;

  const _AmountCard({
    required this.value,
    required this.label,
    required this.context,
  });

  @override
  Widget build(BuildContext outerContext) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.dividerColor),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_drop_down,
                  color: context.textSecondary,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 13, color: context.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
