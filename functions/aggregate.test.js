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
