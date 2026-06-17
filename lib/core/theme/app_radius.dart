import 'package:flutter/material.dart';

/// Centralised border-radius scale used throughout the app.
///
/// Usage:  BorderRadius.circular(AppRadius.medium)
class AppRadius {
  AppRadius._();

  static const double small = 12.0;
  static const double medium = 16.0;
  static const double large = 20.0;
  static const double xl = 24.0;
  static const double pill = 40.0;

  static BorderRadius get smallBR => BorderRadius.circular(small);
  static BorderRadius get mediumBR => BorderRadius.circular(medium);
  static BorderRadius get largeBR => BorderRadius.circular(large);
  static BorderRadius get xlBR => BorderRadius.circular(xl);
  static BorderRadius get pillBR => BorderRadius.circular(pill);
}
