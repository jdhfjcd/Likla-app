import 'package:flutter/material.dart';

/// ログイン・新規登録画面の入力欄の見た目（グレーの塗りつぶし＋左のアイコン）。
InputDecoration authFieldDecoration(String hint, IconData icon) {
  return InputDecoration(
    hintText: hint,
    prefixIcon: Icon(icon, color: Colors.black54),
    filled: true,
    fillColor: Colors.grey[100],
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide.none,
    ),
  );
}
