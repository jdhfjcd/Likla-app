import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/place.dart';
import '../services/places_service.dart';
import '../utils/helpers.dart';
import '../widgets/likla_app_bar.dart';
import '../widgets/review_card.dart';

class RestaurantDetailScreen extends StatefulWidget {
  const RestaurantDetailScreen({super.key, required this.place});

  final Place place;

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  bool _isLiked = false;
  bool _likeBusy = false;

  double? _rating;
  int? _ratingCount;
  List<String> _photoRefs = [];
  List<PlaceReview> _reviews = [];
  bool _isLoadingDetails = true;

  Place get _place => widget.place;

  /// ログイン中ユーザーの、この店舗の「いいね」ドキュメント。
  DocumentReference<Map<String, dynamic>>? get _favoriteRef {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('favorites')
        .doc(_place.placeId);
  }

  @override
  void initState() {
    super.initState();
    _rating = _place.rating;
    _checkIfLiked();
    _fetchDetails();
  }

  /// Place Details API で写真（最大10枚）・評価・クチコミ（最大5件）を取得する。
  Future<void> _fetchDetails() async {
    final fallbackPhotos = _place.photoRef != null ? [_place.photoRef!] : <String>[];
    try {
      final details = await PlacesService.instance.fetchDetails(_place.placeId);
      if (!mounted) return;
      setState(() {
        _rating = details.rating ?? _rating;
        _ratingCount = details.ratingCount;
        _photoRefs = details.photoRefs.isNotEmpty ? details.photoRefs : fallbackPhotos;
        _reviews = details.reviews;
        _isLoadingDetails = false;
      });
    } catch (e) {
      debugPrint('店舗詳細の取得に失敗しました: $e');
      if (!mounted) return;
      setState(() {
        _photoRefs = fallbackPhotos;
        _isLoadingDetails = false;
      });
    }
  }

  Future<void> _checkIfLiked() async {
    final ref = _favoriteRef;
    if (ref == null) return;
    try {
      final doc = await ref.get();
      if (mounted) setState(() => _isLiked = doc.exists);
    } catch (e) {
      debugPrint('いいね状態の取得に失敗しました: $e');
    }
  }

  Future<void> _toggleLike() async {
    final ref = _favoriteRef;
    if (ref == null || _likeBusy) return;

    final next = !_isLiked;
    setState(() {
      _isLiked = next; // 先に画面へ反映し、失敗したら戻す
      _likeBusy = true;
    });
    try {
      if (next) {
        await ref.set({
          'placeId': _place.placeId,
          'name': _place.name,
          'lat': _place.lat,
          'lng': _place.lng,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.delete();
      }
    } catch (e) {
      debugPrint('いいねの更新に失敗しました: $e');
      if (mounted) {
        setState(() => _isLiked = !next);
        showSnack(context, 'いいねを更新できませんでした。');
      }
    } finally {
      if (mounted) setState(() => _likeBusy = false);
    }
  }

  /// Google Map アプリ（またはブラウザ）で該当店舗を開く
  Future<void> _launchGoogleMaps() async {
    final url = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${_place.lat},${_place.lng}',
      'query_place_id': _place.placeId,
    });
    try {
      final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!opened && mounted) showSnack(context, 'Google マップを開けませんでした。');
    } catch (e) {
      debugPrint('Google マップを開けませんでした: $e');
      if (mounted) showSnack(context, 'Google マップを開けませんでした。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final rating = _rating;

    return Scaffold(
      appBar: const LiklaAppBar(automaticallyImplyLeading: true),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            // --- 1. 店名 ＆ いいねボタン ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(_place.name,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, height: 1.2)),
                  ),
                  IconButton(
                    icon: Icon(
                      _isLiked ? Icons.favorite : Icons.favorite_border,
                      color: _isLiked ? Colors.red : Colors.black,
                      size: 32,
                    ),
                    onPressed: _toggleLike,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // --- 2. Google Map の写真（横スクロール） ---
            SizedBox(height: 240, child: _buildPhotos()),
            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- 3. 評価（星マーク） ---
                  Row(
                    children: [
                      const Text('評価：', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (rating == null)
                        const Text('評価なし', style: TextStyle(fontSize: 18))
                      else ...[
                        for (var i = 0; i < 5; i++)
                          Icon(i < rating.round() ? Icons.star : Icons.star_border,
                              color: Colors.amber, size: 28),
                        const SizedBox(width: 8),
                        Text(rating.toStringAsFixed(1),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        if (_ratingCount != null) ...[
                          const SizedBox(width: 4),
                          Text('（$_ratingCount件）',
                              style: const TextStyle(fontSize: 14, color: Colors.grey)),
                        ],
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),

                  // --- 4. 外部リンク ---
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _launchGoogleMaps,
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Google Mapで開く',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- 5. Google マップのクチコミ ---
                  _buildReviews(),
                  // TODO: 平均滞在時間・混み具合・レビュー投稿（旧実装は git 履歴の
                  //       restaurant_detail_screen.dart にコメントアウトで残っている）
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  /// Google マップのクチコミ欄。API の仕様で最大5件までなので、全件は Google マップへ誘導する。
  Widget _buildReviews() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('クチコミ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Google マップのクチコミ', style: TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 12),
        if (_isLoadingDetails)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator(color: Colors.black)),
          )
        else if (_reviews.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              children: [
                Icon(Icons.rate_review_outlined, color: Colors.grey, size: 32),
                SizedBox(height: 8),
                Text('まだクチコミはありません', style: TextStyle(color: Colors.grey)),
              ],
            ),
          )
        else ...[
          for (final review in _reviews) ...[
            ReviewCard(review: review),
            const SizedBox(height: 12),
          ],
          if ((_ratingCount ?? 0) > _reviews.length)
            Center(
              child: OutlinedButton(
                onPressed: _launchGoogleMaps,
                child: Text('Google マップで$_ratingCount件のクチコミを見る'),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildPhotos() {
    if (_isLoadingDetails) {
      return const Center(child: CircularProgressIndicator(color: Colors.black));
    }
    if (_photoRefs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(16)),
          child: _buildNoImagePlaceholder(),
        ),
      );
    }

    final photoWidth = MediaQuery.sizeOf(context).width * 0.8;
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      itemCount: _photoRefs.length,
      itemBuilder: (context, index) {
        return Container(
          width: photoWidth,
          margin: const EdgeInsets.only(right: 16.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.grey[200],
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.network(
            PlacesService.instance.photoUrl(_photoRefs[index], maxWidth: 800),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => _buildNoImagePlaceholder(),
          ),
        );
      },
    );
  }

  Widget _buildNoImagePlaceholder() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.storefront, size: 48, color: Colors.grey),
          SizedBox(height: 8),
          Text('No Image', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
