import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// 平日のお昼に「今の混み具合どうだった？」と通知して、スタンプの報告を促す。
///
/// 端末内で予約するローカル通知なので、サーバーやプッシュ通知の設定は不要。
class LunchReminderService {
  LunchReminderService._();

  static final LunchReminderService instance = LunchReminderService._();

  /// 通知する時刻（日本時間）。多くの大学で2限が終わって昼休みが混み始める頃。
  static const hour = 12;
  static const minute = 45;

  static const _prefsKey = 'lunchReminderEnabled';

  /// 月〜金の5件。通知IDは曜日の番号（1〜5）をそのまま使う。
  static const _weekdays = [
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  ];

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Tokyo'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // 権限は「オンにしたとき」に聞くので、起動時には聞かない
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefsKey) ?? false;
    } catch (e) {
      debugPrint('通知設定を読み込めませんでした: $e');
      return false;
    }
  }

  /// 通知をオンにする。通知の許可がもらえなかった場合は false。
  Future<bool> enable() async {
    await _ensureInitialized();
    if (!await _requestPermission()) return false;

    for (final weekday in _weekdays) {
      await _plugin.zonedSchedule(
        id: weekday,
        scheduledDate: nextInstanceOf(weekday, tz.TZDateTime.now(tz.local)),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'lunch_reminder',
            'お昼の混み具合リマインダー',
            channelDescription: '平日のお昼に、学食の混み具合の報告をお願いする通知',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        // 正確な時刻のアラームには特別な権限が要るので、数分ずれてもよい方式にする
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: '今の学食、混んでた？',
        body: 'スタンプで教えてね。みんなの「空いてる学食」探しに役立ちます🍛',
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
    await _setEnabled(true);
    return true;
  }

  Future<void> disable() async {
    await _ensureInitialized();
    for (final weekday in _weekdays) {
      await _plugin.cancel(id: weekday);
    }
    await _setEnabled(false);
  }

  Future<bool> _requestPermission() async {
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;

    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true, badge: false) ?? false;
    }
    return false;
  }

  Future<void> _setEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, value);
    } catch (e) {
      debugPrint('通知設定を保存できませんでした: $e');
    }
  }

  /// [from] より後で最初に来る「[weekday] の 12:45」。
  @visibleForTesting
  static tz.TZDateTime nextInstanceOf(int weekday, tz.TZDateTime from) {
    var date = tz.TZDateTime(from.location, from.year, from.month, from.day, hour, minute);
    while (date.weekday != weekday || !date.isAfter(from)) {
      date = date.add(const Duration(days: 1));
    }
    return date;
  }
}
