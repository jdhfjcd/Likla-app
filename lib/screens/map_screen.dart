import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'restaurant_detail_screen.dart';
import 'my_page_screen.dart'; // マイページへのリンクを追加

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  Set<Marker> _markers = {};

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
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showTopErrorSnackBar("位置情報サービスがOFFになっています");
      return;
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showTopErrorSnackBar("位置情報の権限が拒否されました");
        return;
      }
    }
    Position position = await Geolocator.getCurrentPosition();
    setState(() => _currentPosition = position);

    // 現在地が確定したら初期検索を実行
    _searchPlaces('レストラン');
  }

  Future<void> _searchPlaces(String query) async {
    if (_currentPosition == null) {
      _showTopErrorSnackBar("現在地がまだ取得できていません。少し待ってから再試行してください。");
      return;
    }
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
        final String apiStatus = data['status'] ?? 'UNKNOWN';

        if (apiStatus == 'OK') {
          final results = data['results'] as List;

          setState(() {
            _markers.clear();
            for (var place in results) {
              final placeLat = place['geometry']['location']['lat'];
              final placeLng = place['geometry']['location']['lng'];
              final placeId = place['place_id'];
              final name = place['name'];
              final rating = place['rating']?.toString() ?? '評価なし';

              _markers.add(
                Marker(
                  markerId: MarkerId(placeId),
                  position: LatLng(placeLat, placeLng),
                  onTap: () => _onMarkerTapped(placeId, name, rating, placeLat, placeLng),
                ),
              );
            }
            _showSearchBar = false; // 成功したらバーを閉じる
          });

          if (results.isNotEmpty && _mapController != null) {
            final first = results.first['geometry']['location'];
            _mapController!.animateCamera(CameraUpdate.newLatLng(LatLng(first['lat'], first['lng'])));
          }
        } else {
          final errMsg = data['error_message'] ?? '原因不明のエラー';
          _showTopErrorSnackBar("Google APIエラー ($apiStatus): $errMsg");
        }
      } else {
        _showTopErrorSnackBar("HTTP通信エラーが発生しました。コード: ${response.statusCode}");
      }
    } catch (e) {
      _showTopErrorSnackBar("例外エラーが発生しました: $e");
    } finally {
      setState(() => _isSearching = false);
    }
  }

  void _showTopErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.redAccent,
        duration: const Duration(seconds: 7),
      ),
    );
  }

  Future<void> _onMarkerTapped(String placeId, String name, String rating, double lat, double lng) async {
    setState(() {
      _selectedPlace = {'placeId': placeId, 'name': name, 'rating': rating, 'lat': lat, 'lng': lng};
      _averageStayTime = null;
    });

    _mapController?.animateCamera(CameraUpdate.newLatLng(LatLng(lat - 0.002, lng)));

    try {
      final snapshot = await FirebaseFirestore.instance.collection('Reviews').where('placeId', isEqualTo: placeId).get();
      final docs = snapshot.docs;
      if (docs.isEmpty) {
        setState(() => _averageStayTime = 0);
      } else {
        double total = 0;
        for (var doc in docs) {
          total += (doc.data()['stayTime'] ?? 0) as num;
        }
        setState(() => _averageStayTime = (total / docs.length).round());
      }
    } catch (e) {
      setState(() => _averageStayTime = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text('Likla', style: TextStyle(fontFamily: 'Sarina', fontSize: 32, color: Colors.black)),
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1.0),
            child: Container(color: Colors.black, height: 1.0, margin: const EdgeInsets.symmetric(horizontal: 16))
        ),
      ),
      body: Stack(
        children: [
          _currentPosition == null
              ? const Center(child: CircularProgressIndicator())
              : GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
              zoom: 15.0,
            ),
            myLocationEnabled: true,
            markers: _markers,
            onMapCreated: (controller) => _mapController = controller,
            onTap: (_) => setState(() {
              _selectedPlace = null;
              _showSearchBar = false;
            }),
          ),

          // 検索ボタン ＆ 検索バー
          Positioned(
            top: 16,
            right: 16,
            child: _showSearchBar
                ? Container(
              width: MediaQuery.of(context).size.width - 32,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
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
                    icon: _isSearching ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search, size: 28),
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
              child: const Icon(Icons.search, color: Colors.black, size: 28),
              onPressed: () => setState(() => _showSearchBar = true),
            ),
          ),

          // 下部のカスタム吹き出しカード
          if (_selectedPlace != null)
            Positioned(
              bottom: 32,
              left: 16,
              right: 16,
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_selectedPlace!['name'], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Text(
                        _averageStayTime == null
                            ? '平均滞在時間: 計算中...'
                            : _averageStayTime == 0
                            ? '平均滞在時間: データなし'
                            : '平均滞在時間: ${_averageStayTime}分',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => RestaurantDetailScreen(
                                  placeData: _selectedPlace!,
                                  stayTime: _averageStayTime,
                                ),
                              ),
                            );
                          },
                          child: const Text('>>詳細を見る', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      // ★アニメーションなしで遷移するメニューバー
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0, // マップ画面
        onTap: (index) {
          if (index == 1) {
            // ホームに戻る
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else if (index == 2) {
            // マイページへ（アニメーションなし）
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, __, ___) => const MyPageScreen(),
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
              ),
            );
          }
        },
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
}