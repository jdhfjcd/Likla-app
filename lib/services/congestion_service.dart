import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// 待ち時間の1件の記録。
class WaitRecord {
  const WaitRecord(this.at, this.minutes);

  final DateTime at;
  final int minutes;
}

class _CacheEntry {
  const _CacheEntry(this.fetchedAt, this.value);

  final DateTime fetchedAt;
  final int? value;
}

/// 学食の待ち時間（過去の記録から算出した推定値）を返すサービス。
class CongestionService {
  CongestionService._();

  static final CongestionService instance = CongestionService._();

  static const _cacheTtl = Duration(minutes: 5);
  final Map<String, _CacheEntry> _cache = {};

  /// [records] のうち、[now] と同じ曜日・前後 [windowMinutes] 分以内のものの平均（分）。
  /// 該当する記録がなければ null。
  static int? estimate(Iterable<WaitRecord> records, DateTime now, {int windowMinutes = 15}) {
    final nowMinutes = now.hour * 60 + now.minute;
    var sum = 0;
    var count = 0;
    for (final r in records) {
      if (r.at.weekday != now.weekday) continue;
      final minutes = r.at.hour * 60 + r.at.minute;
      if ((minutes - nowMinutes).abs() <= windowMinutes) {
        sum += r.minutes;
        count++;
      }
    }
    return count == 0 ? null : (sum / count).round();
  }

  /// 複数の学食の待ち時間をまとめて取得する（学食ID → 分。データなし・失敗は null）。
  Future<Map<String, int?>> getEstimatedWaitTimes(
    Iterable<String> ids, {
    bool forceRefresh = false,
  }) async {
    final entries = await Future.wait(
      ids.map((id) async => MapEntry(id, await getEstimatedWaitTime(id, forceRefresh: forceRefresh))),
    );
    return Map<String, int?>.fromEntries(entries);
  }

  /// 直近3週間 + 昨年の同時期（前後3週間）の記録から待ち時間を推定する。
  /// 結果は5分間キャッシュする。データがない・取得に失敗した場合は null。
  Future<int?> getEstimatedWaitTime(String gakusyokuId, {bool forceRefresh = false}) async {
    final cached = _cache[gakusyokuId];
    if (!forceRefresh && cached != null && DateTime.now().difference(cached.fetchedAt) < _cacheTtl) {
      return cached.value;
    }

    final now = DateTime.now();
    final threeWeeksAgo = now.subtract(const Duration(days: 21));
    final lastYearNow = DateTime(now.year - 1, now.month, now.day, now.hour, now.minute);
    final lastYearStart = lastYearNow.subtract(const Duration(days: 21));
    final lastYearEnd = lastYearNow.add(const Duration(days: 21));

    try {
      final base = FirebaseFirestore.instance
          .collection('Congestion')
          .where('gakusyokuId', isEqualTo: gakusyokuId);

      // 2つのクエリは独立しているので並列で実行する
      final snapshots = await Future.wait([
        base.where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(threeWeeksAgo)).get(),
        base
            .where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(lastYearStart))
            .where('created_at', isLessThanOrEqualTo: Timestamp.fromDate(lastYearEnd))
            .get(),
      ]);

      final records = <WaitRecord>[];
      for (final doc in [...snapshots[0].docs, ...snapshots[1].docs]) {
        final data = doc.data();
        final createdAt = data['created_at'];
        final wait = num.tryParse('${data['waitTime']}')?.round();
        if (createdAt is Timestamp && wait != null) {
          records.add(WaitRecord(createdAt.toDate(), wait));
        }
      }

      final value = estimate(records, now);
      _cache[gakusyokuId] = _CacheEntry(DateTime.now(), value);
      return value;
    } catch (e) {
      debugPrint('待ち時間の取得に失敗しました ($gakusyokuId): $e');
      return null;
    }
  }
}
