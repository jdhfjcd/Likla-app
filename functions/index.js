const { setGlobalOptions } = require('firebase-functions/v2');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const logger = require('firebase-functions/logger');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');

const { summarize, WINDOW_MS } = require('./aggregate');

initializeApp();
// Firestore と同じ東京リージョンで動かす。暴走しても課金が膨らまないよう台数に上限を付ける。
setGlobalOptions({ region: 'asia-northeast1', maxInstances: 5 });

/**
 * 混み具合スタンプ（Congestion）が1件届くたびに、その学食の直近の報告を集計し、
 * `Gakusyoku` ドキュメントの `live` フィールドに書き込む。
 * アプリは `Gakusyoku` を購読しているので、書き込むとすぐ画面に反映される。
 */
exports.onCongestionReport = onDocumentCreated('Congestion/{reportId}', async (event) => {
  const report = event.data?.data();
  const gakusyokuId = report?.gakusyokuId;
  if (typeof gakusyokuId !== 'string' || gakusyokuId === '') return;

  const db = getFirestore();
  const now = new Date();

  const snapshot = await db
    .collection('Congestion')
    .where('gakusyokuId', '==', gakusyokuId)
    .where('created_at', '>=', Timestamp.fromMillis(now.getTime() - WINDOW_MS))
    .get();

  const summary = summarize(
    snapshot.docs.map((doc) => {
      const d = doc.data();
      return { uid: d.uid, level: d.level, at: d.created_at?.toDate?.() };
    }),
    now,
  );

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

      if (!summary) {
        if (current) tx.update(target.ref, { live: FieldValue.delete() });
        return;
      }
      // 関数が同時に動いたとき、古い集計結果で新しい結果を上書きしない
      if (summary.updatedAt.getTime() < currentAt) return;

      tx.update(target.ref, {
        live: {
          level: summary.level,
          minutes: summary.minutes,
          reports: summary.reports,
          updatedAt: Timestamp.fromDate(summary.updatedAt),
        },
      });
    });
  }
});
