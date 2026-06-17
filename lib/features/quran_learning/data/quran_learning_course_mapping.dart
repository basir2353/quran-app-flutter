import 'package:flutter/material.dart';

IconData qlIconFromKey(String? key) {
  switch (key) {
    case 'menu_book':
      return Icons.menu_book_rounded;
    case 'auto_stories':
      return Icons.auto_stories_rounded;
    case 'mic':
      return Icons.mic_rounded;
    case 'military_tech':
      return Icons.military_tech_rounded;
    case 'star':
      return Icons.star_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'mosque':
      return Icons.mosque_rounded;
    default:
      return Icons.menu_book_rounded;
  }
}

Color qlColorFromHex(String? hex) {
  if (hex == null || hex.isEmpty) return const Color(0xFF2E7D32);
  var h = hex.trim();
  if (h.startsWith('#')) h = h.substring(1);
  if (h.length == 6) {
    return Color(int.parse('FF$h', radix: 16));
  }
  if (h.length == 8) {
    return Color(int.parse(h, radix: 16));
  }
  return const Color(0xFF2E7D32);
}
