const test = require('node:test');
const assert = require('node:assert/strict');
const { summarize } = require('./aggregate');

const now = new Date('2026-11-16T03:30:00Z'); // 12:30 JST
const minutesAgo = (m) => new Date(now.getTime() - m * 60 * 1000);

test('報告がなければ null', () => {
  assert.equal(summarize([], now), null);
});

test('20分より前の報告は使わない', () => {
  assert.equal(summarize([{ uid: 'a', level: 4, at: minutesAgo(21) }], now), null);
});

test('1件だけならそのスタンプになる', () => {
  const s = summarize([{ uid: 'a', level: 2, at: minutesAgo(1) }], now);
  assert.equal(s.level, 2);
  assert.equal(s.minutes, 10);
  assert.equal(s.reports, 1);
});

test('同じユーザーの連打は最新の1件だけ数える', () => {
  const s = summarize(
    [
      { uid: 'a', level: 4, at: minutesAgo(3) },
      { uid: 'a', level: 4, at: minutesAgo(2) },
      { uid: 'a', level: 0, at: minutesAgo(1) },
      { uid: 'b', level: 0, at: minutesAgo(1) },
    ],
    now,
  );
  assert.equal(s.level, 0);
  assert.equal(s.reports, 2);
});

test('新しい報告ほど重く数える', () => {
  // 新しい「激混み」と古い「ガラガラ」なら、激混み寄りになる
  const s = summarize(
    [
      { uid: 'a', level: 4, at: minutesAgo(0) },
      { uid: 'b', level: 0, at: minutesAgo(19) },
    ],
    now,
  );
  assert.ok(s.level >= 3);
  assert.deepEqual(s.updatedAt, minutesAgo(0));
});

test('範囲外のスタンプや壊れたデータは無視する', () => {
  const s = summarize(
    [
      { uid: 'a', level: 9, at: minutesAgo(1) },
      { uid: 'b', level: 1.5, at: minutesAgo(1) },
      { uid: 'c', level: 1, at: undefined },
      { uid: 'd', level: 1, at: minutesAgo(1) },
    ],
    now,
  );
  assert.equal(s.level, 1);
  assert.equal(s.reports, 1);
});

const { trendKey, shouldCountTrend } = require('./aggregate');

test('曜日と時間帯のキーは日本時間で決める', () => {
  // 2026-11-16 03:34 UTC = 月曜 12:34 JST → 12*4 + 2 = 50
  assert.deepEqual(trendKey(new Date('2026-11-16T03:34:00Z')), { day: 'd1', slot: 's50' });
  // 2026-11-15 15:00 UTC = 月曜 0:00 JST（UTC ではまだ日曜）
  assert.deepEqual(trendKey(new Date('2026-11-15T15:00:00Z')), { day: 'd1', slot: 's0' });
  // 日曜は 7
  assert.equal(trendKey(new Date('2026-11-15T03:00:00Z')).day, 'd7');
});

test('同じ人の10分以内の連続報告は傾向に数えない', () => {
  const report = { id: 'r2', uid: 'a', at: minutesAgo(0) };
  assert.equal(shouldCountTrend(report, [report]), true);
  assert.equal(shouldCountTrend(report, [report, { id: 'r1', uid: 'a', at: minutesAgo(5) }]), false);
  assert.equal(shouldCountTrend(report, [report, { id: 'r1', uid: 'a', at: minutesAgo(15) }]), true);
  assert.equal(shouldCountTrend(report, [report, { id: 'r1', uid: 'b', at: minutesAgo(5) }]), true);
});
