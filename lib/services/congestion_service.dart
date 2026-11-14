import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// 混み具合スタンプ。[value] は Firestore に保存する値（functions/aggregate.js と対応）。
enum CongestionLevel {
  empty(0, 'ガラガラ', '😆'),
  quiet(1, '空いてる', '🙂'),
  moderate(2, 'ちょい混み', '😐'),
  busy(3, '混んでる', '😣'),
  packed(4, '激混み', '🔥');

  const CongestionLevel(this.value, this.label, this.emoji);

  final int value;
  final String label;
  final String emoji;

  /// 待ち時間の目安（分）
  int get minutes => value * 5;

  /// 「約10分」「20分以上」のような表示用の文字列
  String get minutesLabel => switch (this) {
        CongestionLevel.empty => '待ちなし',
        CongestionLevel.packed => '20分以上',
        _ => '約$minutes分',
      };

  static CongestionLevel? fromValue(Object? value) {
    if (value is! num) return null;
    for (final level in CongestionLevel.values) {
      if (level.value == value) return level;
    }
    return null;
  }
}

/// Cloud Functions が集計した「今の混み具合」（`Gakusyoku.live`）。
class LiveCongestion {
  const LiveCongestion({required this.level, required this.reports, required this.updatedAt});

  /// 最後の報告からこれ以上経ったら「最近の報告なし」とみなす（集計の期間と同じ）
  static const freshFor = Duration(minutes: 20);

  final CongestionLevel level;

  /// 集計に使った報告の人数
  final int reports;

  /// 最新の報告の時刻
  final DateTime updatedAt;

  static LiveCongestion? fromMap(Object? data) {
    if (data is! Map) return null;
    final level = CongestionLevel.fromValue(data['level']);
    final updatedAt = data['updatedAt'];
    if (level == null || updatedAt is! Timestamp) return null;
    return LiveCongestion(
      level: level,
      reports: (data['reports'] as num?)?.toInt() ?? 0,
      updatedAt: updatedAt.toDate(),
    );
  }

  bool isFresh(DateTime now) => now.difference(updatedAt) <= freshFor;

  /// 「3分前・2人が報告」
  String describe(DateTime now) {
    final minutes = now.difference(updatedAt).inMinutes;
    final ago = minutes <= 0 ? 'たった今' : '$minutes分前';
    return '$ago・$reports人が報告';
  }
}

/// 報告の間隔が短すぎるときに投げる。
class ReportCooldownException implements Exception {
  const ReportCooldownException(this.remaining);

  final Duration remaining;
}

/// 混み具合スタンプの送信。
class CongestionService {
  CongestionService._();

  static final CongestionService instance = CongestionService._();

  /// 同じ学食への報告は、この間隔をあける
  static const cooldown = Duration(minutes: 10);

  final Map<String, DateTime> _lastReportedAt = {};

  /// あと何分で報告できるか（今すぐ報告できるなら null）。
  Duration? cooldownRemaining(String gakusyokuId, {DateTime? now}) {
    final last = _lastReportedAt[gakusyokuId];
    if (last == null) return null;
    final remaining = cooldown - (now ?? DateTime.now()).difference(last);
    return remaining > Duration.zero ? remaining : null;
  }

  /// スタンプを送る。集計は Cloud Functions が行い、数秒で `Gakusyoku.live` に反映される。
  Future<void> report(String gakusyokuId, CongestionLevel level) async {
    final remaining = cooldownRemaining(gakusyokuId);
    if (remaining != null) throw ReportCooldownException(remaining);

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('ログインしていません');

    await FirebaseFirestore.instance.collection('Congestion').add({
      'gakusyokuId': gakusyokuId,
      'level': level.value,
      'uid': uid,
      'created_at': FieldValue.serverTimestamp(),
    });
    _lastReportedAt[gakusyokuId] = DateTime.now();
  }
}
