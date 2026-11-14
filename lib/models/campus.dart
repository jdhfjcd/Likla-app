import '../utils/helpers.dart';

/// Firestore `University` コレクションの1ドキュメント（大学 × キャンパス）。
class Campus {
  const Campus({
    required this.univId,
    required this.univName,
    required this.campusName,
    this.photoUrl,
    this.lat,
    this.lng,
  });

  final String univId;
  final String univName;
  final String campusName;
  final String? photoUrl;

  /// キャンパスの中心の座標（混み具合を報告できる範囲の判定に使う）。未登録なら null
  final double? lat;
  final double? lng;

  factory Campus.fromMap(Map<String, dynamic> data) {
    return Campus(
      univId: data['univId']?.toString() ?? '',
      univName: data['univname']?.toString() ?? '不明',
      campusName: data['campas']?.toString() ?? '',
      photoUrl: httpUrlOrNull(data['photo_reference_campas']),
      lat: (data['lat'] as num?)?.toDouble(),
      lng: (data['lng'] as num?)?.toDouble(),
    );
  }
}
