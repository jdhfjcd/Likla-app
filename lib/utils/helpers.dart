import 'package:flutter/material.dart';

/// http(s) で始まる文字列だけを URL として返す。それ以外は null。
String? httpUrlOrNull(Object? value) {
  final s = value?.toString();
  return (s != null && s.startsWith('http')) ? s : null;
}

/// 「和泉キャンパス」「和泉」のような表記ゆれを吸収するため、末尾の「キャンパス」を取り除く。
String normalizeCampusName(String? name) =>
    (name ?? '').trim().replaceAll(RegExp(r'キャンパス$'), '');

/// 表示用のキャンパス名（必ず末尾に「キャンパス」が1つ付く。空なら空文字）。
String campusLabel(String? name) {
  final n = normalizeCampusName(name);
  return n.isEmpty ? '' : '${n}キャンパス';
}

/// SnackBar を表示する共通処理。
void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
