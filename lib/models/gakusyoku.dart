import '../services/congestion_service.dart';
import '../utils/helpers.dart';

/// Firestore `Gakusyoku` コレクションの1ドキュメント（学食）。
class Gakusyoku {
  const Gakusyoku({
    required this.id,
    required this.name,
    required this.univId,
    this.photoUrl,
    this.live,
    this.trend,
  });

  /// `gakusyokuId`（混み具合スタンプとの紐付けに使う）
  final String id;
  final String name;
  final String univId;
  final String? photoUrl;

  /// Cloud Functions が集計した今の混み具合（報告がまだ無ければ null）
  final LiveCongestion? live;

  /// 曜日・時間帯ごとのいつもの混み具合（報告がまだ無ければ null）
  final CongestionTrend? trend;

  factory Gakusyoku.fromMap(Map<String, dynamic> data, {String fallbackId = ''}) {
    return Gakusyoku(
      id: data['gakusyokuId']?.toString() ?? fallbackId,
      name: data['gakusyokuName']?.toString() ?? '食堂名なし',
      univId: data['univId']?.toString() ?? '',
      photoUrl: httpUrlOrNull(data['photo_reference_gakusyoku']),
      live: LiveCongestion.fromMap(data['live']),
      trend: CongestionTrend.fromMap(data['trend']),
    );
  }
}
