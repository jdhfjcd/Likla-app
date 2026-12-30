import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// デモ・スクリーンショット撮影用の現在地（「緯度,経度」）。
///
/// 例: flutter run --dart-define=DEMO_LOCATION=35.69601,139.7410713
/// デバッグビルドで指定したときだけ有効。リリースビルドでは必ず本物の現在地を使う。
const _demoLocation = String.fromEnvironment('DEMO_LOCATION');

/// 現在地を取得する。デモ用の現在地が指定されていれば、それを返す。
Future<Position> getAppPosition(LocationSettings settings) async {
  if (kDebugMode && _demoLocation.isNotEmpty) {
    final parts = _demoLocation.split(',');
    debugPrint('デモ用の現在地を使います: $_demoLocation');
    return Position(
      latitude: double.parse(parts[0].trim()),
      longitude: double.parse(parts[1].trim()),
      timestamp: DateTime.now(),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
  return Geolocator.getCurrentPosition(locationSettings: settings);
}
