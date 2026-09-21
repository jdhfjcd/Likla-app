import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/place.dart';

/// Place Details API から取得した追加情報。
class PlaceDetails {
  const PlaceDetails({this.rating, this.photoRefs = const []});

  final double? rating;
  final List<String> photoRefs;
}

/// Google Places API へのアクセスをまとめたサービス。
///
/// API キーの参照や URL 組み立て（クエリの URL エンコード含む）をここに集約している。
class PlacesService {
  PlacesService._();

  static final PlacesService instance = PlacesService._();

  static const _host = 'maps.googleapis.com';
  static const _timeout = Duration(seconds: 10);

  String get _apiKey => dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '';

  /// 現在地の周辺（半径1.5km）を [query] で検索する。
  Future<List<Place>> searchNearby(String query, double lat, double lng) async {
    final uri = Uri.https(_host, '/maps/api/place/textsearch/json', {
      'query': query,
      'location': '$lat,$lng',
      'radius': '1500',
      'language': 'ja',
      'key': _apiKey,
    });
    final data = await _getJson(uri);
    final status = data['status'];
    if (status == 'ZERO_RESULTS') return const [];
    if (status != 'OK') throw Exception('Places API status: $status');

    final places = <Place>[];
    for (final result in data['results'] as List) {
      try {
        places.add(Place.fromSearchResult(result as Map<String, dynamic>));
      } catch (e) {
        // 想定外の形式の1件だけを飛ばし、他の結果は表示する
        debugPrint('Place の解析に失敗しました: $e');
      }
    }
    return places;
  }

  /// 評価と写真（最大10枚）を取得する。
  Future<PlaceDetails> fetchDetails(String placeId) async {
    final uri = Uri.https(_host, '/maps/api/place/details/json', {
      'place_id': placeId,
      'fields': 'photos,rating',
      'key': _apiKey,
    });
    final data = await _getJson(uri);
    final status = data['status'];
    if (status != 'OK') throw Exception('Places API status: $status');

    final result = data['result'] as Map<String, dynamic>;
    final photos = (result['photos'] as List?) ?? const [];
    return PlaceDetails(
      rating: (result['rating'] as num?)?.toDouble(),
      photoRefs: photos
          .take(10)
          .map((p) => (p as Map<String, dynamic>)['photo_reference'])
          .whereType<String>()
          .toList(),
    );
  }

  /// 写真表示用の URL。
  String photoUrl(String photoReference, {int maxWidth = 400}) {
    return Uri.https(_host, '/maps/api/place/photo', {
      'maxwidth': '$maxWidth',
      'photoreference': photoReference,
      'key': _apiKey,
    }).toString();
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('Places API HTTP ${response.statusCode}');
    }
    return json.decode(response.body) as Map<String, dynamic>;
  }
}
