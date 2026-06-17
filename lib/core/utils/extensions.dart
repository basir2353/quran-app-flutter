import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Removes Quranic annotation marks (ۛ ۭ ۝ ۞ etc.) that render as black circles/dots.
String stripQuranicMarkers(String text) {
  return text.replaceAll(RegExp(r'[\u06D6-\u06ED]'), '');
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }

  String toArabicNumber() {
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const arabic = [
      '\u0660',
      '\u0661',
      '\u0662',
      '\u0663',
      '\u0664',
      '\u0665',
      '\u0666',
      '\u0667',
      '\u0668',
      '\u0669',
    ];

    String result = this;
    for (int i = 0; i < english.length; i++) {
      result = result.replaceAll(english[i], arabic[i]);
    }
    return result;
  }
}

extension IntExtension on int {
  String toArabicNumber() {
    return toString().toArabicNumber();
  }

  String toSurahNumber() {
    return toString().padLeft(3, '0');
  }

  String toAyahNumber() {
    return toString().padLeft(3, '0');
  }
}

extension ContextExtension on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get textTheme => theme.textTheme;
  ColorScheme get colorScheme => theme.colorScheme;
  MediaQueryData get mediaQuery => MediaQuery.of(this);
  Size get screenSize => mediaQuery.size;
  double get screenWidth => screenSize.width;
  double get screenHeight => screenSize.height;
  EdgeInsets get padding => mediaQuery.padding;
  bool get isRTL => Directionality.of(this) == TextDirection.rtl;

  /// Pops when there is a route to pop (e.g. after [push]); otherwise goes to [MainShell] at `/home`.
  ///
  /// Needed for flows opened with [GoRouter.go] (no stack entry), where [pop] is a no-op.
  void popOrGoHome() {
    if (canPop()) {
      pop();
    } else {
      go('/home');
    }
  }
}

extension ListExtension<T> on List<T> {
  List<T> safeSublist(int start, [int? end]) {
    if (start >= length) return [];
    return sublist(start, end != null && end > length ? length : end);
  }
}
