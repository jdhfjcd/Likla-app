import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/place.dart';

/// Google マップのクチコミ1件。
///
/// Google の規約上、表示するときは投稿者名（[authorName]）を必ず出す。
class PlaceReview {
  const PlaceReview({
    required this.authorName,
    required this.text,
    this.rating,
    this.relativeTime,
    this.authorUrl,
    this.profilePhotoUrl,
  });

  factory PlaceReview.fromJson(Map<String, dynamic> json) {
    return PlaceReview(
      authorName: json['author_name']?.toString() ?? '匿名',
      text: json['text']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt(),
      relativeTime: json['relative_time_description']?.toString(),
      authorUrl: json['author_url']?.toString(),
      profilePhotoUrl: json['profile_photo_url']?.toString(),
    );
  }

  final String authorName;
  final String text;
  final int? rating;

  /// 「1 か月前」のような投稿時期の表記。
  final String? relativeTime;
  final String? authorUrl;
  final String? profilePhotoUrl;
}

/// Place Details API から取得した追加情報。
class PlaceDetails {
  const PlaceDetails({
    this.rating,
    this.ratingCount,
    this.photoRefs = const [],
    this.reviews = const [],
  });

  final double? rating;

  /// 評価の件数（Google マップ上のクチコミ総数）。
  final int? ratingCount;
  final List<String> photoRefs;

  /// クチコミ（API の仕様で最大5件）。
  final List<PlaceReview> reviews;
}

/// Google Places API へのアクセスをまとめたサービス。
///
/// API キーの参照や URL 組み立て（クエリの URL エンコード含む）をここに集約している。
class PlacesService {
  PlacesService._();

  static final PlacesService instance = PlacesService._();

  static const _host = 'maps.googleapis.com';
  static const _timeout = Duration(seconds: 10);

  String get _apiKey => dotenv.env['PLACES_API_KEY'] ?? '';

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

  /// 評価・写真（最大10枚）・クチコミ（最大5件）を取得する。
  ///
  /// rating と reviews は同じ料金区分（Atmosphere Data）なので、reviews を足しても料金は変わらない。
  Future<PlaceDetails> fetchDetails(String placeId) async {
    final uri = Uri.https(_host, '/maps/api/place/details/json', {
      'place_id': placeId,
      'fields': 'photos,rating,user_ratings_total,reviews',
      'language': 'ja',
      'reviews_sort': 'most_relevant',
      'key': _apiKey,
    });
    final data = await _getJson(uri);
    final status = data['status'];
    if (status != 'OK') throw Exception('Places API status: $status');

    final result = data['result'] as Map<String, dynamic>;
    final photos = (result['photos'] as List?) ?? const [];
    final reviews = <PlaceReview>[];
    for (final r in (result['reviews'] as List?) ?? const []) {
      try {
        final review = PlaceReview.fromJson(r as Map<String, dynamic>);
        if (review.text.trim().isNotEmpty) reviews.add(review); // 星だけで本文のないものは出さない
      } catch (e) {
        debugPrint('クチコミの解析に失敗しました: $e');
      }
    }
    return PlaceDetails(
      rating: (result['rating'] as num?)?.toDouble(),
      ratingCount: (result['user_ratings_total'] as num?)?.toInt(),
      reviews: reviews,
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
