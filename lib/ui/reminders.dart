import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../state/progress.dart';

/// Günlük çalışma hatırlatması.
/// Önümüzdeki 7 gün için birer bildirim planlanır; bugün zaten çalıştıysan bugünkü atlanır.
/// Uygulama her açıldığında ve her XP kazanıldığında yeniden planlanır.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _baseId = 100;
  static const _days = 7;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminder',
      'Günlük hatırlatma',
      channelDescription: 'Her gün çalışmayı hatırlatır',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
      }
      await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      _ready = true;
    } catch (e) {
      debugPrint('Hatırlatma başlatılamadı: $e');
    }
  }

  /// Android 13+ bildirim izni ister. İzin verildiyse true.
  static Future<bool> requestPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    return await android.requestNotificationsPermission() ?? false;
  }

  static String _message(int dayOffset) {
    final s = progress.displayStreak;
    final options = [
      s > 0 ? '🔥 $s günlük serini koru! Birkaç dakika yeter.' : '📚 Bugün İngilizceye 5 dakika ayır!',
      '🦊 Emma seni bekliyor. Bugünkü dersini yapalım mı?',
      progress.dueCardCount > 0
          ? '🃏 Tekrar zamanı gelen ${progress.dueCardCount} kelime kartın var.'
          : '🎙️ Bugün biraz telaffuz pratiği yapmaya ne dersin?',
      '⚡ Günlük hedefin: ${progress.dailyGoal} XP. Hadi başlayalım!',
    ];
    return options[dayOffset % options.length];
  }

  static Future<void> reschedule() async {
    await init();
    if (!_ready) return;
    try {
      for (var i = 0; i < _days; i++) {
        await _plugin.cancel(id: _baseId + i);
      }
      if (!progress.reminderOn) return;
      final now = tz.TZDateTime.now(tz.local);
      for (var d = 0; d < _days; d++) {
        final when = tz.TZDateTime(tz.local, now.year, now.month, now.day + d, progress.reminderHour,
            progress.reminderMinute);
        if (!when.isAfter(now)) continue;
        if (d == 0 && progress.practicedToday) continue;
        await _plugin.zonedSchedule(
          id: _baseId + d,
          scheduledDate: when,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'Lisan',
          body: _message(d),
        );
      }
    } catch (e) {
      debugPrint('Hatırlatma planlanamadı: $e');
    }
  }
}
