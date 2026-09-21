import 'package:flutter/material.dart';

/// 右からシャープにスライドインする画面遷移（150ms）。
Route<T> slideRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 150),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final tween = Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutQuart));
      return SlideTransition(position: animation.drive(tween), child: child);
    },
  );
}
