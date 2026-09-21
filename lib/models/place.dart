/// Google Places API で取得した店舗情報。
class Place {
  const Place({
    required this.placeId,
    required this.name,
    required this.lat,
    required this.lng,
    this.rating,
    this.photoRef,
  });

  final String placeId;
  final String name;
  final double lat;
  final double lng;
  final double? rating;
  final String? photoRef;

  /// Text Search API の `results` の1要素から生成する。
  factory Place.fromSearchResult(Map<String, dynamic> json) {
    final location = (json['geometry'] as Map<String, dynamic>)['location'] as Map<String, dynamic>;
    final photos = json['photos'];
    String? photoRef;
    if (photos is List && photos.isNotEmpty) {
      photoRef = (photos.first as Map<String, dynamic>)['photo_reference'] as String?;
    }
    return Place(
      placeId: json['place_id'] as String,
      name: (json['name'] ?? '') as String,
      lat: (location['lat'] as num).toDouble(),
      lng: (location['lng'] as num).toDouble(),
      rating: (json['rating'] as num?)?.toDouble(),
      photoRef: photoRef,
    );
  }

  /// ユーザーの `favorites` サブコレクションのドキュメントから生成する。
  factory Place.fromFavorite(Map<String, dynamic> data) {
    return Place(
      placeId: data['placeId']?.toString() ?? '',
      name: data['name']?.toString() ?? '名称不明',
      lat: (data['lat'] as num?)?.toDouble() ?? 0,
      lng: (data['lng'] as num?)?.toDouble() ?? 0,
    );
  }
}
