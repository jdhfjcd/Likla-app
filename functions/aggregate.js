/**
 * 混み具合スタンプの集計ロジック（Firestore に依存しない純粋な関数）。
 *
 * スタンプ（level）と待ち時間の対応:
 *   0 ガラガラ(0分) / 1 空いてる(5分) / 2 ちょい混み(10分) / 3 混んでる(15分) / 4 激混み(20分以上)
 */

/** 集計対象にする報告の期間 */
const WINDOW_MS = 20 * 60 * 1000;

/** 端末時計のずれなどで「未来」の報告が来ても、これくらいまでは許容する */
const FUTURE_TOLERANCE_MS = 60 * 1000;

const MIN_LEVEL = 0;
const MAX_LEVEL = 4;

/**
 * 直近の報告から「今の混み具合」を求める。
 *
 * - 直近 {@link WINDOW_MS} 以内の報告だけを使う
 * - 同じユーザーの報告は最新の1件だけ数える（連打で結果を動かせないように）
 * - 新しい報告ほど重く数える（20分前の報告は今の報告の半分の重み）
 *
 * @param {{uid: string, level: number, at: Date}[]} reports
 * @param {Date} now
 * @returns {{level: number, minutes: number, reports: number, updatedAt: Date} | null}
 *   対象の報告がなければ null
 */
function summarize(reports, now) {
  const nowMs = now.getTime();

  const latestByUser = new Map();
  for (const r of reports) {
    if (!r || typeof r.uid !== 'string' || !(r.at instanceof Date)) continue;
    if (!Number.isInteger(r.level) || r.level < MIN_LEVEL || r.level > MAX_LEVEL) continue;
    const age = nowMs - r.at.getTime();
    if (age > WINDOW_MS || age < -FUTURE_TOLERANCE_MS) continue;

    const prev = latestByUser.get(r.uid);
    if (!prev || r.at > prev.at) latestByUser.set(r.uid, r);
  }
  if (latestByUser.size === 0) return null;

  let weightedSum = 0;
  let totalWeight = 0;
  let updatedAt = null;
  for (const r of latestByUser.values()) {
    const age = Math.max(0, nowMs - r.at.getTime());
    const weight = 1 - 0.5 * (age / WINDOW_MS);
    weightedSum += r.level * weight;
    totalWeight += weight;
    if (!updatedAt || r.at > updatedAt) updatedAt = r.at;
  }

  const level = Math.min(MAX_LEVEL, Math.max(MIN_LEVEL, Math.round(weightedSum / totalWeight)));
  return { level, minutes: level * 5, reports: latestByUser.size, updatedAt };
}

module.exports = { summarize, WINDOW_MS, MIN_LEVEL, MAX_LEVEL };
