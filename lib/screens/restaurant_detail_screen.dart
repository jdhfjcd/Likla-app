import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class RestaurantDetailScreen extends StatefulWidget {
  final Map<String, dynamic> placeData;
  final int? stayTime;

  const RestaurantDetailScreen({super.key, required this.placeData, this.stayTime});

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  bool isLiked = false;
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  final String _googleApiKey = dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '';

  // 複数写真を保存するためのリスト
  List<String> _photoReferences = [];
  bool _isLoadingPhotos = true;

  @override
  void initState() {
    super.initState();
    _checkIfLiked();
    _fetchAdditionalPhotos(); // 画面を開いた時に写真を複数枚取得する
  }

  // Google Place Details API を叩いて写真を最大10枚取得する
  Future<void> _fetchAdditionalPhotos() async {
    final placeId = widget.placeData['placeId'];
    final url = 'https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&fields=photos&key=$_googleApiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && data['result']['photos'] != null) {
          final photos = data['result']['photos'] as List;
          setState(() {
            // 最大10枚まで photo_reference を抽出
            _photoReferences = photos.take(10).map((p) => p['photo_reference'] as String).toList();
            _isLoadingPhotos = false;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('写真の取得に失敗しました: $e');
    }

    // 取得失敗時、または写真がない場合は前の画面から渡された1枚だけをセットする
    if (mounted) {
      setState(() {
        if (widget.placeData['photoRef'] != null) {
          _photoReferences = [widget.placeData['photoRef']];
        }
        _isLoadingPhotos = false;
      });
    }
  }

  Future<void> _checkIfLiked() async {
    if (uid == null) return;
    final doc = await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('favorites').doc(widget.placeData['placeId'])
        .get();

    if (mounted) setState(() => isLiked = doc.exists);
  }

  Future<void> _toggleLike() async {
    if (uid == null) return;
    final docRef = FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('favorites').doc(widget.placeData['placeId']);

    if (isLiked) {
      await docRef.delete();
    } else {
      await docRef.set({
        'placeId': widget.placeData['placeId'],
        'name': widget.placeData['name'],
        'lat': widget.placeData['lat'],
        'lng': widget.placeData['lng'],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    setState(() => isLiked = !isLiked);
  }

  Future<void> _launchHotpepper() async {
    final query = Uri.encodeComponent(widget.placeData['name']);
    final url = Uri.parse('https://www.hotpepper.jp/CSP/psh010/doSearch?KEYWORD=$query');
    if (await canLaunchUrl(url)) await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  // Google Mapアプリ（またはブラウザ）で該当店舗を開く
  Future<void> _launchGoogleMaps() async {
    final double lat = widget.placeData['lat'];
    final double lng = widget.placeData['lng'];
    final String placeId = widget.placeData['placeId'];

    // 公式のUniversal URL Schemeを使ってGoogle Mapsを開く
    final url = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng&query_place_id=$placeId');

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      debugPrint('Google Mapを開けませんでした');
    }
  }

  @override
  Widget build(BuildContext context) {
    double ratingNum = double.tryParse(widget.placeData['rating'].toString()) ?? 0.0;
    List<Widget> stars = List.generate(5, (index) {
      return Icon(index < ratingNum.round() ? Icons.star : Icons.star_border, color: Colors.amber, size: 28);
    });

    return Scaffold(
      backgroundColor: Colors.white,
      // ★ 復活させたヘッダー部分
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'L',
                style: TextStyle(
                  fontFamily: 'Sarina',
                  fontSize: 32,
                  color: Color(0xFFFF4D4F), // ★最初のLだけ赤色にする
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextSpan(
                text: 'ikla',
                style: TextStyle(
                  fontFamily: 'Sarina',
                  fontSize: 32,
                  color: Colors.black, // 残りの文字は黒
                ),
              ),
            ],
          ),
        ),
        centerTitle: false,
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1.0),
            child: Container(color: Colors.black, height: 1.0, margin: const EdgeInsets.symmetric(horizontal: 16))
        ),
      ),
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
                      child: Text(widget.placeData['name'], style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, height: 1.2))
                  ),
                  IconButton(
                    icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? Colors.red : Colors.black, size: 32),
                    onPressed: _toggleLike,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // --- 2. Google Mapの写真（横スクロール対応） ---
            SizedBox(
              height: 240,
              child: _isLoadingPhotos
                  ? const Center(child: CircularProgressIndicator(color: Colors.black))
                  : _photoReferences.isEmpty
                  ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(16)),
                  child: _buildNoImagePlaceholder(),
                ),
              )
                  : ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                itemCount: _photoReferences.length,
                itemBuilder: (context, index) {
                  return Container(
                    width: MediaQuery.of(context).size.width * 0.8,
                    margin: const EdgeInsets.only(right: 16.0),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: Colors.grey[200],
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.network(
                      'https://maps.googleapis.com/maps/api/place/photo?maxwidth=800&photoreference=${_photoReferences[index]}&key=$_googleApiKey',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildNoImagePlaceholder(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // --- 以下の要素は padding で囲む ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- 3. 評価（星マーク） ---
                  Row(
                      children: [
                        const Text('評価：', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ...stars,
                        const SizedBox(width: 8),
                        Text(widget.placeData['rating'].toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))
                      ]
                  ),
                  const SizedBox(height: 8),

                  // --- 4. 外部リンク群 ---
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        GestureDetector(
                          onTap: _launchGoogleMaps,
                          child: const Text('>>Google Mapで開く', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 15)),
                        ),
                        const SizedBox(height: 8),
                        // GestureDetector(
                        //   onTap: _launchHotpepper,
                        //   child: const Text('>>Hotpepperグルメへ', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 15)),
                        // ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // // --- 5. 平均滞在時間 ---
                  // Row(
                  //   crossAxisAlignment: CrossAxisAlignment.baseline,
                  //   textBaseline: TextBaseline.alphabetic,
                  //   children: [
                  //     const Text('平均滞在時間：', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  //     Text(
                  //         widget.stayTime == null || widget.stayTime == 0 ? 'データなし' : '${widget.stayTime}',
                  //         style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)
                  //     ),
                  //     if (widget.stayTime != null && widget.stayTime! > 0) const Text(' 分', style: TextStyle(fontSize: 16)),
                  //   ],
                  // ),
                  // const SizedBox(height: 24),
                  //
                  // // --- 6. 混み具合 ---
                  // Row(
                  //   children: [
                  //     const Text('混み具合：', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  //     Container(
                  //       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  //       decoration: BoxDecoration(color: Colors.yellow, borderRadius: BorderRadius.circular(20)),
                  //       child: const Text('そこそこ混み', style: TextStyle(fontWeight: FontWeight.bold)),
                  //     ),
                  //   ],
                  // ),
                  // const SizedBox(height: 48),
                  //
                  // // --- 7. レビュー投稿ボタン ---
                  // SizedBox(
                  //   width: double.infinity,
                  //   height: 56,
                  //   child: OutlinedButton(
                  //     onPressed: () {
                  //       // TODO: レビュー投稿画面への遷移
                  //     },
                  //     style: OutlinedButton.styleFrom(
                  //         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  //         side: const BorderSide(color: Colors.black, width: 2)
                  //     ),
                  //     child: const Text('レビューを投稿する', style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold)),
                  //   ),
                  // ),
                  // const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoImagePlaceholder() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.storefront, size: 48, color: Colors.grey),
          SizedBox(height: 8),
          Text("No Image", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}