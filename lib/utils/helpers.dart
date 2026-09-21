import 'package:flutter/material.dart';

/// http:// または https:// で始まる文字列だけを URL として返す。それ以外は null。
String? httpUrlOrNull(Object? value) {
  final s = value?.toString().trim();
  if (s == null) return null;
  return (s.startsWith('http://') || s.startsWith('https://')) ? s : null;
}

/// 「和泉キャンパス」「和泉」のような表記ゆれを吸収するため、末尾の「キャンパス」を取り除く。
String normalizeCampusName(String? name) =>
    (name ?? '').trim().replaceAll(RegExp(r'キャンパス$'), '');

/// 表示用のキャンパス名（必ず末尾に「キャンパス」が1つ付く。空なら空文字）。
String campusLabel(String? name) {
  final n = normalizeCampusName(name);
  return n.isEmpty ? '' : '$nキャンパス';
}

/// SnackBar を表示する共通処理。
void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
