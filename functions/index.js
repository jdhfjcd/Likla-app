const { setGlobalOptions } = require('firebase-functions/v2');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const logger = require('firebase-functions/logger');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');

const { summarize, trendKey, shouldCountTrend, WINDOW_MS, MIN_LEVEL, MAX_LEVEL } = require('./aggregate');

initializeApp();
// Firestore と同じ東京リージョンで動かす。暴走しても課金が膨らまないよう台数に上限を付ける。
setGlobalOptions({ region: 'asia-northeast1', maxInstances: 5 });

/**
 * 混み具合スタンプ（Congestion）が1件届くたびに、その学食の `Gakusyoku` ドキュメントを更新する。
 *
 * - `live`  : 直近20分の報告から求めた「今の混み具合」
 * - `trend` : 曜日（日本時間）× 15分枠ごとのスタンプの合計と件数（「いつもの混み具合」用）
 *
 * アプリは `Gakusyoku` を購読しているので、書き込むとすぐ画面に反映される。
 */
exports.onCongestionReport = onDocumentCreated('Congestion/{reportId}', async (event) => {
  const data = event.data?.data();
  const gakusyokuId = data?.gakusyokuId;
  if (typeof gakusyokuId !== 'string' || gakusyokuId === '') return;

  const db = getFirestore();
  const now = new Date();

  const snapshot = await db
    .collection('Congestion')
    .where('gakusyokuId', '==', gakusyokuId)
    .where('created_at', '>=', Timestamp.fromMillis(now.getTime() - WINDOW_MS))
    .get();

  const recent = snapshot.docs.map((doc) => {
    const d = doc.data();
    return { id: doc.id, uid: d.uid, level: d.level, at: d.created_at?.toDate?.() };
  });
  const summary = summarize(recent, now);

  const report = { id: event.params.reportId, uid: data.uid, level: data.level, at: data.created_at?.toDate?.() };
  const validLevel = Number.isInteger(report.level) && report.level >= MIN_LEVEL && report.level <= MAX_LEVEL;
  const trend = validLevel && shouldCountTrend(report, recent) ? trendKey(report.at) : null;

  // Gakusyoku のドキュメントIDは自動採番なので、gakusyokuId フィールドで探す
  const targets = await db.collection('Gakusyoku').where('gakusyokuId', '==', gakusyokuId).get();
  if (targets.empty) {
    logger.warn('学食が見つかりません', { gakusyokuId });
    return;
  }

  for (const target of targets.docs) {
    await db.runTransaction(async (tx) => {
      const current = (await tx.get(target.ref)).get('live');
      const currentAt = current?.updatedAt?.toMillis?.() ?? 0;
      const update = {};

      if (trend) {
        update[`trend.${trend.day}.${trend.slot}.sum`] = FieldValue.increment(report.level);
        update[`trend.${trend.day}.${trend.slot}.count`] = FieldValue.increment(1);
      }

      if (!summary) {
        if (current) update.live = FieldValue.delete();
      } else if (summary.updatedAt.getTime() >= currentAt) {
        // 関数が同時に動いたとき、古い集計結果で新しい結果を上書きしない
        update.live = {
          level: summary.level,
          minutes: summary.minutes,
          reports: summary.reports,
          updatedAt: Timestamp.fromDate(summary.updatedAt),
        };
      }

      if (Object.keys(update).length > 0) tx.update(target.ref, update);
    });
  }
});
