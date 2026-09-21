import 'package:flutter_test/flutter_test.dart';
import 'package:likla/models/campus.dart';
import 'package:likla/models/gakusyoku.dart';
import 'package:likla/models/place.dart';
import 'package:likla/services/congestion_service.dart';
import 'package:likla/services/university_repository.dart';
import 'package:likla/utils/helpers.dart';

void main() {
  group('CongestionService.estimate', () {
    // 2026-09-21 は月曜日
    final now = DateTime(2026, 9, 21, 12, 0);

    test('同じ曜日・前後15分以内の記録だけを平均する', () {
      final records = [
        WaitRecord(DateTime(2026, 9, 14, 12, 10), 10), // 月曜・+10分 → 対象
        WaitRecord(DateTime(2026, 9, 7, 11, 50), 20), // 月曜・-10分 → 対象
        WaitRecord(DateTime(2026, 9, 15, 12, 0), 99), // 火曜 → 除外
        WaitRecord(DateTime(2026, 9, 14, 13, 0), 99), // 月曜だが1時間後 → 除外
      ];
      expect(CongestionService.estimate(records, now), 15);
    });

    test('該当する記録がなければ null（0分ではない）', () {
      expect(CongestionService.estimate(const [], now), isNull);
      expect(CongestionService.estimate([WaitRecord(DateTime(2026, 9, 15, 12, 0), 5)], now), isNull);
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
