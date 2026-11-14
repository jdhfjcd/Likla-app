import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likla/models/campus.dart';
import 'package:likla/models/gakusyoku.dart';
import 'package:likla/models/place.dart';
import 'package:likla/screens/top_screen.dart';
import 'package:likla/services/congestion_service.dart';
import 'package:likla/services/location_check.dart';
import 'package:likla/services/lunch_reminder_service.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:likla/services/university_repository.dart';
import 'package:likla/utils/helpers.dart';

void main() {
  group('混み具合', () {
    final now = DateTime(2026, 11, 16, 12, 30);
    LiveCongestion live(CongestionLevel level, int minutesAgo) => LiveCongestion(
          level: level,
          reports: 1,
          updatedAt: now.subtract(Duration(minutes: minutesAgo)),
        );

    test('スタンプと待ち時間の対応', () {
      expect(CongestionLevel.values.map((l) => l.minutes), [0, 5, 10, 15, 20]);
      expect(CongestionLevel.packed.minutesLabel, '20分以上');
      expect(CongestionLevel.fromValue(2), CongestionLevel.moderate);
      expect(CongestionLevel.fromValue(9), isNull);
    });

    test('Firestore の live を読める・壊れていれば null', () {
      final parsed = LiveCongestion.fromMap({
        'level': 3,
        'reports': 2,
        'updatedAt': Timestamp.fromDate(now),
      });
      expect(parsed?.level, CongestionLevel.busy);
      expect(parsed?.reports, 2);
      expect(LiveCongestion.fromMap({'level': 3}), isNull);
      expect(LiveCongestion.fromMap(null), isNull);
    });

    test('20分を過ぎた報告は古いとみなす', () {
      expect(live(CongestionLevel.busy, 20).isFresh(now), isTrue);
      expect(live(CongestionLevel.busy, 21).isFresh(now), isFalse);
      expect(live(CongestionLevel.busy, 3).describe(now), '3分前・1人が報告');
    });

    test('空いている順に並べ、報告がない・古い学食は最後', () {
      Gakusyoku g(String id, LiveCongestion? l) => Gakusyoku(id: id, name: id, univId: '1', live: l);
      final sorted = sortByCongestion([
        g('none', null),
        g('busy', live(CongestionLevel.busy, 1)),
        g('stale', live(CongestionLevel.empty, 30)),
        g('quiet', live(CongestionLevel.quiet, 5)),
      ], now);
      expect(sorted.map((e) => e.id), ['quiet', 'busy', 'none', 'stale']);
    });
  });

  group('いつもの混み具合', () {
    // 2026-11-16 は月曜。12:30 JST = 03:30 UTC → 枠 s50、前後の s49・s51 も含める
    final now = DateTime.utc(2026, 11, 16, 3, 30);

    test('前後15分の報告を合わせ、3件以上あれば平均を出す', () {
      final trend = CongestionTrend.fromMap({
        'd1': {
          's49': {'sum': 4, 'count': 1},
          's50': {'sum': 6, 'count': 2},
          's52': {'sum': 0, 'count': 9}, // 範囲外
        },
      });
      final result = trend!.levelAt(now);
      expect(result?.level, CongestionLevel.busy); // 10 / 3 ≒ 3
      expect(result?.reports, 3);
    });

    test('報告が少ない・曜日が違う・壊れたデータは null', () {
      expect(CongestionTrend.fromMap({'d1': {'s50': {'sum': 2, 'count': 2}}})!.levelAt(now), isNull);
      expect(CongestionTrend.fromMap({'d2': {'s50': {'sum': 9, 'count': 3}}})!.levelAt(now), isNull);
      expect(CongestionTrend.fromMap({'d1': 'x'}), isNull);
      expect(CongestionTrend.fromMap(null), isNull);
    });

    test('今の報告がなければ、いつもの混み具合で並べる', () {
      final quietUsually = Gakusyoku(
        id: 'trend',
        name: 'trend',
        univId: '1',
        trend: CongestionTrend.fromMap({'d1': {'s50': {'sum': 0, 'count': 3}}}),
      );
      const noData = Gakusyoku(id: 'none', name: 'none', univId: '1');
      expect(sortByCongestion([noData, quietUsually], now).map((g) => g.id), ['trend', 'none']);
    });
  });

  group('報告できる範囲', () {
    const izumi = Campus(univId: '2', univName: '明治大学', campusName: '和泉', lat: 35.6711614, lng: 139.6483178);

    test('キャンパスから1km以内なら報告できる', () {
      expect(isNearCampus(izumi, 35.6715, 139.6490), isTrue); // すぐ近く
      expect(isNearCampus(izumi, 35.6980, 139.7621), isFalse); // 駿河台（約10km）
    });

    test('座標が未登録のキャンパスは止めない', () {
      const unknown = Campus(univId: '1', univName: 'x', campusName: 'y');
      expect(isNearCampus(unknown, 0, 0), isTrue);
    });
  });

  group('お昼のリマインダー', () {
    setUpAll(() {
      tz_data.initializeTimeZones();
    });

    test('次に来るその曜日の 12:45 を返す', () {
      final tokyo = tz.getLocation('Asia/Tokyo');
      final mondayMorning = tz.TZDateTime(tokyo, 2026, 11, 16, 9); // 月曜 9:00
      expect(LunchReminderService.nextInstanceOf(DateTime.monday, mondayMorning),
          tz.TZDateTime(tokyo, 2026, 11, 16, 12, 45));
      expect(LunchReminderService.nextInstanceOf(DateTime.friday, mondayMorning),
          tz.TZDateTime(tokyo, 2026, 11, 20, 12, 45));
      final mondayAfternoon = tz.TZDateTime(tokyo, 2026, 11, 16, 13); // 月曜 13:00 → 翌週
      expect(LunchReminderService.nextInstanceOf(DateTime.monday, mondayAfternoon),
          tz.TZDateTime(tokyo, 2026, 11, 23, 12, 45));
    });
  });

  group('キャンパス名', () {
    test('normalizeCampusName / campusLabel は表記ゆれを吸収する', () {
      expect(normalizeCampusName('和泉キャンパス'), '和泉');
      expect(normalizeCampusName('和泉'), '和泉');
      expect(campusLabel('和泉'), '和泉キャンパス');
      expect(campusLabel('和泉キャンパス'), '和泉キャンパス');
      expect(campusLabel(''), '');
      expect(campusLabel(null), '');
    });

    test('UniversityRepository.find は「和泉」でも「和泉キャンパス」に一致する', () {
      const all = [
        Campus(univId: '2', univName: '明治大学', campusName: '和泉キャンパス'),
        Campus(univId: '1', univName: '明治大学', campusName: '駿河台キャンパス'),
      ];
      expect(UniversityRepository.find(all, '明治大学', '和泉')?.univId, '2');
      expect(UniversityRepository.find(all, '明治大学', '和泉キャンパス')?.univId, '2');
      expect(UniversityRepository.find(all, '法政大学', '和泉'), isNull);
      expect(UniversityRepository.find(all, null, '和泉'), isNull);
    });
  });

  group('モデル', () {
    test('httpUrlOrNull は http(s) だけを通す', () {
      expect(httpUrlOrNull('https://example.com/a.jpg'), 'https://example.com/a.jpg');
      expect(httpUrlOrNull(''), isNull);
      expect(httpUrlOrNull(null), isNull);
      expect(httpUrlOrNull('photo_reference'), isNull);
      expect(httpUrlOrNull('httpfoo'), isNull);
      expect(httpUrlOrNull(' https://example.com/a.jpg '), 'https://example.com/a.jpg');
    });

    test('Gakusyoku.fromMap は実際のフィールド名を読む', () {
      final g = Gakusyoku.fromMap({
        'gakusyokuId': 3,
        'gakusyokuName': 'カフェパンセ',
        'univId': '1',
        'photo_reference_gakusyoku': '',
      });
      expect(g.id, '3');
      expect(g.name, 'カフェパンセ');
      expect(g.photoUrl, isNull);
    });

    test('Place.fromSearchResult は int の座標や評価なしでも読める', () {
      final p = Place.fromSearchResult({
        'place_id': 'abc',
        'name': '店',
        'geometry': {
          'location': {'lat': 35, 'lng': 139.5},
        },
      });
      expect(p.lat, 35.0);
      expect(p.lng, 139.5);
      expect(p.rating, isNull);
      expect(p.photoRef, isNull);
    });
  });
}
