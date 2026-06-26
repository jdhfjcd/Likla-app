import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'restaurant_detail_screen.dart';
import 'my_page_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  final Set<Marker> _markers = {};

  bool _isSearching = false;
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();

  Map<String, dynamic>? _selectedPlace;
  int? _averageStayTime;

  // 環境変数からAPIキーを取得
  final String _googleApiKey = dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '';

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  /// 初期化処理（現在地取得 → レストラン検索）
  Future<void> _initializeMap() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition();
    if (mounted) {
      setState(() => _currentPosition = position);
      _searchPlaces('レストラン');
    }
  }

  /// Google Places API を用いた周辺検索
  Future<void> _searchPlaces(String query) async {
    if (_currentPosition == null) return;
    setState(() {
      _isSearching = true;
      _selectedPlace = null;
    });

    final lat = _currentPosition!.latitude;
    final lng = _currentPosition!.longitude;
    final url = 'https://maps.googleapis.com/maps/api/place/textsearch/json?query=$query&location=$lat,$lng&radius=1500&language=ja&key=$_googleApiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          final results = data['results'] as List;

          setState(() {
            _markers.clear();
            for (var place in results) {
              final placeId = place['place_id'];
              final location = place['geometry']['location'];

              // 写真の参照キー（photo_reference）があれば取得
              String? photoReference;
              if (place['photos'] != null && place['photos'].isNotEmpty) {
                photoReference = place['photos'][0]['photo_reference'];
              }

              _markers.add(
                Marker(
                  markerId: MarkerId(placeId),
                  position: LatLng(location['lat'], location['lng']),
                  onTap: () => _onMarkerTapped(
                    placeId,
                    place['name'],
                    place['rating']?.toString() ?? '-',
                    location['lat'],
                    location['lng'],
                    photoReference,
                  ),
                ),
              );
            }
            _showSearchBar = false;
          });
        }
      }
    } catch (e) {
      debugPrint('検索エラー: $e');
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  /// マーカーがタップされた時の処理
  Future<void> _onMarkerTapped(String placeId, String name, String rating, double lat, double lng, String? photoRef) async {
    setState(() {
      _selectedPlace = {
        'placeId': placeId,
        'name': name,
        'rating': rating,
        'lat': lat,
        'lng': lng,
        'photoRef': photoRef, // 写真情報も保持
      };
      _averageStayTime = null;
    });

    // ポップアップが隠れないよう、少し上にカメラをずらす
    _mapController?.animateCamera(CameraUpdate.newLatLng(LatLng(lat - 0.002, lng)));

    // Firestoreから滞在時間を計算
    try {
      final snapshot = await FirebaseFirestore.instance.collection('Reviews').where('placeId', isEqualTo: placeId).get();
      double total = 0;
      for (var doc in snapshot.docs) {
        total += (doc.data()['stayTime'] ?? 0) as num;
      }
      if (mounted) {
        setState(() => _averageStayTime = snapshot.docs.isEmpty ? 0 : (total / snapshot.docs.length).round());
      }
    } catch (e) {
      if (mounted) setState(() => _averageStayTime = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ★復活させたヘッダー
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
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
      body: Stack(
        children: [
          // 1. マップ本体
          _currentPosition == null
              ? const Center(child: CircularProgressIndicator(color: Colors.black))
              : GoogleMap(
            initialCameraPosition: CameraPosition(target: LatLng(_currentPosition!.latitude, _currentPosition!.longitude), zoom: 15.0),
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false, // 右下の不要なGoogleマップツールバーを非表示
            markers: _markers,
            onMapCreated: (controller) => _mapController = controller,
            onTap: (_) => setState(() => _selectedPlace = null),
          ),

          // 2. 検索バー（右上）
          _buildSearchBar(),

          // 3. 詳細ポップアップカード（下部）
          _buildPopupCard(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        onTap: (index) {
          if (index == 1) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else if (index == 2) {
            // マイページへ（フェードインで高速切り替え）
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) => const MyPageScreen(),
                transitionDuration: const Duration(milliseconds: 100),
                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
              ),
            );
          }
        }, // ★ここ！この「},」が抜けていました！
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.location_on, size: 40, color: Color(0xFFFF4D4F)), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.home, size: 32, color: Colors.black), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.person, size: 32, color: Colors.black), label: ''),
        ],
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
    );
  }

  // --- 以下、UIを構築する部品（メソッド） ---

  /// 右上に配置する検索バー＆ボタン
  Widget _buildSearchBar() {
    return Positioned(
      top: 16, // ヘッダーが付いたので、少し上（16）に調整
      right: 16,
      child: _showSearchBar
          ? Container(
        width: MediaQuery.of(context).size.width - 32,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'ジャンルを検索',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 24),
                ),
                onSubmitted: (value) {
                  if (value.isNotEmpty) _searchPlaces(value);
                },
              ),
            ),
            IconButton(
              icon: _isSearching
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.search, size: 28),
              onPressed: () {
                if (_searchController.text.isNotEmpty) _searchPlaces(_searchController.text);
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
      )
          : FloatingActionButton(
        backgroundColor: Colors.white,
        elevation: 4,
        child: const Icon(Icons.search, color: Colors.black, size: 28),
        onPressed: () => setState(() => _showSearchBar = true),
      ),
    );
  }

  /// 下部に配置する詳細ポップアップカード（フェードイン・アニメーション付き）
  Widget _buildPopupCard() {
    return Positioned(
      bottom: 32,
      left: 16,
      right: 16,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        opacity: _selectedPlace != null ? 1.0 : 0.0, // タップされたらフェードイン
        child: _selectedPlace == null ? const SizedBox.shrink() : GestureDetector(
          onTap: () {
            // ★サクッと高速スライドで詳細画面へ飛ぶように修正しました！
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) =>
                    RestaurantDetailScreen(placeData: _selectedPlace!, stayTime: _averageStayTime),
                transitionDuration: const Duration(milliseconds: 150),
                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                  const begin = Offset(1.0, 0.0);
                  const end = Offset.zero;
                  final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: Curves.easeOutQuart));
                  return SlideTransition(position: animation.drive(tween), child: child);
                },
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 8))
                ]
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 左側：テキスト情報
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _selectedPlace!['name'],
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 20),
                          const SizedBox(width: 4),
                          Text(
                              _selectedPlace!['rating'],
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Align(
                          alignment: Alignment.bottomRight,
                          child: Text("詳細へ >", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black))
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),

                // 右側：店舗写真（APIから取得、なければグレー背景）
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 88,
                    height: 88,
                    color: Colors.grey[200],
                    child: _selectedPlace!['photoRef'] != null
                        ? Image.network(
                      'https://maps.googleapis.com/maps/api/place/photo?maxwidth=400&photoreference=${_selectedPlace!['photoRef']}&key=$_googleApiKey',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildNoImagePlaceholder(),
                    )
                        : _buildNoImagePlaceholder(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 画像がない場合のプレースホルダー
  Widget _buildNoImagePlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.storefront, color: Colors.grey[400], size: 32),
        const SizedBox(height: 4),
        Text("No Image", style: TextStyle(color: Colors.grey[500], fontSize: 10)),
      ],
    );
  }
}