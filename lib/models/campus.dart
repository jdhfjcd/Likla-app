import '../utils/helpers.dart';

/// Firestore `University` コレクションの1ドキュメント（大学 × キャンパス）。
class Campus {
  const Campus({
    required this.univId,
    required this.univName,
    required this.campusName,
    this.photoUrl,
  });

  final String univId;
  final String univName;
  final String campusName;
  final String? photoUrl;

  factory Campus.fromMap(Map<String, dynamic> data) {
    return Campus(
      univId: data['univId']?.toString() ?? '',
      univName: data['univname']?.toString() ?? '不明',
      campusName: data['campas']?.toString() ?? '',
      photoUrl: httpUrlOrNull(data['photo_reference_campas']),
    );
  }
}
