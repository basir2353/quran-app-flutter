import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_app/presentation/widgets/sadaqa_bottom_nav.dart';

/// Wraps Sadaqa flows with a **dedicated** bottom bar (not the main app tabs).
///
/// Tabs: Donate, People, Payments, Chat → `/scanner/login`.
class SadaqaShellScaffold extends StatelessWidget {
  const SadaqaShellScaffold({super.key, required this.child});

  final Widget child;

  static int _selectedIndexForPath(String path) {
    if (path.contains('/sadaqa/payments')) return 2;
    if (path.contains('/sadaqa/chat')) return 3;
    if (path.contains('/sadaqa/select-recipient') ||
        path.contains('/sadaqa/recipient-detail')) {
      return 1;
    }
    if (path.contains('/sadaqa/give')) return 0;
    if (path.contains('/sadaqa/make-donation')) return 0;
    return 0;
  }

  void _onNavTap(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/sadaqa/give');
        break;
      case 1:
        context.go('/sadaqa/select-recipient');
        break;
      case 2:
        context.go('/sadaqa/payments');
        break;
      case 3:
        context.go('/sadaqa/chat');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final tab = _selectedIndexForPath(path);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: child,
      bottomNavigationBar: SadaqaBottomNav(
        currentIndex: tab,
        onTap: (i) => _onNavTap(context, i),
      ),
    );
  }
}
