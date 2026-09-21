import '../utils/helpers.dart';

/// Firestore `Gakusyoku` コレクションの1ドキュメント（学食）。
class Gakusyoku {
  const Gakusyoku({
    required this.id,
    required this.name,
    required this.univId,
    this.photoUrl,
  });

  /// `gakusyokuId`（Congestion コレクションとの紐付けに使う）
  final String id;
  final String name;
  final String univId;
  final String? photoUrl;

  factory Gakusyoku.fromMap(Map<String, dynamic> data, {String fallbackId = ''}) {
    return Gakusyoku(
      id: data['gakusyokuId']?.toString() ?? fallbackId,
      name: data['gakusyokuName']?.toString() ?? '食堂名なし',
      univId: data['univId']?.toString() ?? '',
      photoUrl: httpUrlOrNull(data['photo_reference_gakusyoku']),
    );
  }
}
