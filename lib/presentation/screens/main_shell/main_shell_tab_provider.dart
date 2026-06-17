import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Selected index for [MainShellScreen] bottom navigation (0–4). Used when
/// navigating from Sadaqa (or other full-screen flows) so the bar stays in sync.
final mainShellTabIndexProvider = StateProvider<int>((ref) => 0);
