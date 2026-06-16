// lib/models/gakusyoku.dart

class Gakusyoku {
  final String id;           // FirestoreのドキュメントID
  final String name;         // 食堂名
  final String univId;       // 大学ID
  final int crowdLevel;      // 混雑度 (1〜5)

  Gakusyoku({
    required this.id,
    required this.name,
    required this.univId,
    required this.crowdLevel,
  });

  // Firestoreからデータを読み込むための「変換器」
  factory Gakusyoku.fromFirestore(Map<String, dynamic> data, String id) {
    return Gakusyoku(
      id: id,
      name: data['name'] ?? '名前なし',
      univId: data['univId'] ?? '',
      crowdLevel: data['crowdLevel'] ?? 1,
    );
  }
}