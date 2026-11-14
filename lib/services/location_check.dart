import 'package:geolocator/geolocator.dart';

import '../models/campus.dart';

/// 混み具合を報告できる、キャンパスの中心からの距離（メートル）。
/// 多摩・相模原などの広いキャンパスでも食堂が収まるよう、少し広めに取っている。
const reportRadiusMeters = 1000.0;

/// 報告前の位置確認の結果。
sealed class LocationCheckResult {
  const LocationCheckResult();
}

/// キャンパスの近くにいる（報告できる）。
class NearCampus extends LocationCheckResult {
  const NearCampus();
}

/// キャンパスから離れている。
class FarFromCampus extends LocationCheckResult {
  const FarFromCampus(this.distanceMeters);

  final double distanceMeters;
}

/// 位置情報がオフ・許可されていない・取得できない。
class LocationUnavailable extends LocationCheckResult {
  const LocationUnavailable(this.message, {this.canOpenSettings = false});

  final String message;
  final bool canOpenSettings;
}

/// キャンパスの座標がまだ登録されていない（この場合は報告を止めない）。
class CampusLocationUnknown extends LocationCheckResult {
  const CampusLocationUnknown();
}

/// [lat]/[lng] が [campus] の中心から [reportRadiusMeters] 以内か。
bool isNearCampus(Campus campus, double lat, double lng) {
  final cLat = campus.lat;
  final cLng = campus.lng;
  if (cLat == null || cLng == null) return true;
  return Geolocator.distanceBetween(lat, lng, cLat, cLng) <= reportRadiusMeters;
}

/// 今いる場所が [campus] の近くか確認する。
Future<LocationCheckResult> checkNearCampus(Campus campus) async {
  final cLat = campus.lat;
  final cLng = campus.lng;
  if (cLat == null || cLng == null) return const CampusLocationUnknown();

  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationUnavailable('位置情報がオフになっています。設定からオンにしてください。');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return const LocationUnavailable('報告するには位置情報の許可が必要です。');
    }
    if (permission == LocationPermission.deniedForever) {
      return const LocationUnavailable(
        '位置情報が許可されていません。設定アプリから許可してください。',
        canOpenSettings: true,
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
    final distance = Geolocator.distanceBetween(position.latitude, position.longitude, cLat, cLng);
    return distance <= reportRadiusMeters ? const NearCampus() : FarFromCampus(distance);
  } catch (e) {
    return const LocationUnavailable('現在地を取得できませんでした。電波の良い場所で再度お試しください。');
  }
}
