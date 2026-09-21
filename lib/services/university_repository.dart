import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/campus.dart';
import '../utils/helpers.dart';

/// `University` コレクションの取得とキャッシュ。
///
/// 大学・キャンパス一覧はほとんど変わらないため、アプリ起動中は1回だけ読み込む。
class UniversityRepository {
  UniversityRepository._();

  static final UniversityRepository instance = UniversityRepository._();

  List<Campus>? _cache;
  Future<List<Campus>>? _inflight;

  Future<List<Campus>> fetchAll({bool refresh = false}) {
    final cached = _cache;
    if (!refresh && cached != null) return Future.value(cached);
    return _inflight ??= _load().whenComplete(() => _inflight = null);
  }

  Future<List<Campus>> _load() async {
    final snapshot = await FirebaseFirestore.instance.collection('University').get();
    final list = snapshot.docs
        .map((doc) => Campus.fromMap(doc.data()))
        .where((c) => c.campusName.isNotEmpty)
        .toList();
    _cache = list;
    return list;
  }

  /// 大学名とキャンパス名から [Campus] を探す。
  ///
  /// 「和泉」と「和泉キャンパス」のような表記ゆれがあっても一致とみなす。
  static Campus? find(List<Campus> all, String? univName, String? campus) {
    if (univName == null || campus == null) return null;
    final univ = univName.trim();
    final key = normalizeCampusName(campus);
    if (univ.isEmpty || key.isEmpty) return null;
    for (final c in all) {
      if (c.univName == univ && normalizeCampusName(c.campusName) == key) return c;
    }
    return null;
  }
}
