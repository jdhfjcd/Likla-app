import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/place.dart';
import '../services/current_position.dart';
import '../services/places_service.dart';
import '../utils/helpers.dart';
import '../utils/routes.dart';
import '../widgets/likla_app_bar.dart';
import 'restaurant_detail_screen.dart';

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
  int _searchSeq = 0; // 古い検索結果が新しい結果を上書きしないようにする

  Place? _selectedPlace;

  String? _locationError;
  bool _canOpenSettings = false;

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _setLocationError(String message, {bool canOpenSettings = false}) {
    if (!mounted) return;
    setState(() {
      _locationError = message;
      _canOpenSettings = canOpenSettings;
    });
  }

  /// 初期化処理（現在地取得 → レストラン検索）
  Future<void> _initializeMap() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _setLocationError('位置情報サービスがオフになっています。');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _setLocationError('位置情報の利用が許可されていません。');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        _setLocationError('位置情報の利用が拒否されています。設定アプリから許可してください。', canOpenSettings: true);
        return;
      }

      final position = await getAppPosition(
        const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _locationError = null;
      });
      await _searchPlaces('レストラン');
    } catch (e) {
      debugPrint('現在地の取得に失敗しました: $e');
      _setLocationError('現在地を取得できませんでした。');
    }
  }

  /// Google Places API を用いた周辺検索
  Future<void> _searchPlaces(String query) async {
    final position = _currentPosition;
    if (position == null) return;

    final seq = ++_searchSeq;
    setState(() {
      _isSearching = true;
      _selectedPlace = null;
    });

    try {
      final places = await PlacesService.instance.searchNearby(
        query,
        position.latitude,
        position.longitude,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _markers
          ..clear()
          ..addAll(places.map(_buildMarker));
        _showSearchBar = false;
      });
      if (places.isEmpty) showSnack(context, '該当するお店が見つかりませんでした。');
    } catch (e) {
      debugPrint('検索エラー: $e');
      if (mounted && seq == _searchSeq) showSnack(context, '検索に失敗しました。通信環境を確認してください。');
    } finally {
      if (mounted && seq == _searchSeq) setState(() => _isSearching = false);
    }
  }

  Marker _buildMarker(Place place) {
    return Marker(
      markerId: MarkerId(place.placeId),
      position: LatLng(place.lat, place.lng),
      onTap: () => _onMarkerTapped(place),
    );
  }

  /// マーカーがタップされた時の処理
  void _onMarkerTapped(Place place) {
    setState(() => _selectedPlace = place);
    // ポップアップが隠れないよう、少し上にカメラをずらす
    _mapController?.animateCamera(CameraUpdate.newLatLng(LatLng(place.lat - 0.002, place.lng)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LiklaAppBar(),
      body: Stack(
        children: [
          _buildMap(),
          if (_currentPosition != null) _buildRecenterButton(),
          if (_currentPosition != null) _buildSearchBar(),
          _buildPopupCard(),
        ],
      ),
    );
  }

  Widget _buildMap() {
    final position = _currentPosition;
    if (position == null) {
      final error = _locationError;
      if (error == null) {
        return const Center(child: CircularProgressIndicator(color: Colors.black));
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              if (_canOpenSettings)
                TextButton(
                  onPressed: Geolocator.openAppSettings,
                  child: const Text('設定を開く'),
                ),
              TextButton(
                onPressed: () {
                  setState(() => _locationError = null);
                  _initializeMap();
                },
                child: const Text('再試行'),
              ),
            ],
          ),
        ),
      );
    }

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(position.latitude, position.longitude),
        zoom: 15.0,
      ),
      myLocationEnabled: true,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false, // 右下の不要なGoogleマップツールバーを非表示
      markers: _markers,
      onMapCreated: (controller) => _mapController = controller,
      onTap: (_) => setState(() => _selectedPlace = null),
    );
  }

  // --- 以下、UIを構築する部品（メソッド） ---

  /// 右上に配置する検索バー＆ボタン
  Widget _buildSearchBar() {
    void submit() {
      final text = _searchController.text.trim();
      if (text.isNotEmpty) _searchPlaces(text);
    }

    void close() {
      _searchController.clear();
      setState(() => _showSearchBar = false);
    }

    return Positioned(
      top: 16,
      right: 16,
      child: _showSearchBar
          ? Container(
              width: MediaQuery.sizeOf(context).width - 32,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.black54),
                    tooltip: '検索を閉じる',
                    onPressed: close,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'ジャンルを検索',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onSubmitted: (_) => submit(),
                    ),
                  ),
                  IconButton(
                    icon: _isSearching
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.search, size: 28),
                    tooltip: '検索する',
                    onPressed: submit,
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            )
          : FloatingActionButton(
              heroTag: 'likla-search-fab',
              backgroundColor: Colors.white,
              elevation: 4,
              child: const Icon(Icons.search, color: Colors.black, size: 28),
              onPressed: () => setState(() => _showSearchBar = true),
            ),
    );
  }

  /// 左上に配置する「現在地に戻る」ボタン（地図を動かした後の復帰用）
  Widget _buildRecenterButton() {
    return Positioned(
      top: 16,
      left: 16,
      child: FloatingActionButton(
        heroTag: 'likla-recenter-fab',
        mini: true,
        backgroundColor: Colors.white,
        elevation: 4,
        tooltip: '現在地に戻る',
        onPressed: _recenterOnCurrentPosition,
        child: const Icon(Icons.my_location, color: Colors.black),
      ),
    );
  }

  void _recenterOnCurrentPosition() {
    final position = _currentPosition;
    if (position == null) return;
    _mapController?.animateCamera(
      CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)),
    );
  }

  /// 下部に配置する詳細ポップアップカード（フェードイン・アニメーション付き）
  Widget _buildPopupCard() {
    final place = _selectedPlace;
    return Positioned(
      bottom: 32,
      left: 16,
      right: 16,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        opacity: place != null ? 1.0 : 0.0,
        child: place == null
            ? const SizedBox.shrink()
            : GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  slideRoute(RestaurantDetailScreen(place: place)),
                ),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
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
                              place.name,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.star, color: Colors.amber, size: 20),
                                const SizedBox(width: 4),
                                Text(
                                  place.rating?.toStringAsFixed(1) ?? '-',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Align(
                              alignment: Alignment.bottomRight,
                              child: Text('詳細へ >',
                                  style: TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      // 右側：店舗写真（なければグレー背景）
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 88,
                          height: 88,
                          color: Colors.grey[200],
                          child: place.photoRef != null
                              ? Image.network(
                                  PlacesService.instance.photoUrl(place.photoRef!, maxWidth: 400),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      _buildNoImagePlaceholder(),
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
        Text('No Image', style: TextStyle(color: Colors.grey[500], fontSize: 10)),
      ],
    );
  }
}
