import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'dataset.dart';
import 'progress.dart';

/// Daily reminder + periodic word notifications (lock-screen learning)
/// + Android home-screen widget sync.
/// Background isolate handler for notification actions.
/// 'Biliyorum' grades the word as correct without opening the app.
@pragma('vm:entry-point')
Future<void> _onBgNotifResponse(NotificationResponse res) async {
  if (res.actionId == 'dilge_know' &&
      res.payload != null &&
      res.payload!.isNotEmpty) {
    await ProgressStore.applyBackgroundGrade(res.payload!, true);
  }
}

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Word id carried by a tapped notification; consumed by the shell.
  String? pendingWordId;

  void _onResponse(NotificationResponse res) {
    if (res.payload != null && res.payload!.isNotEmpty) {
      pendingWordId = res.payload;
    }
  }

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const _channelReminder = 'daily_reminder';
  static const _channelWord = 'word_drop';

  Future<void> init() async {
    if (!_supported) return;
    tz.initializeTimeZones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveBackgroundNotificationResponse: _onBgNotifResponse,
      onDidReceiveNotificationResponse: _onResponse,
    );
    if (_isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
    _ready = true;
  }

  /// Evening reminder if daily goal not met. Idempotent per call.
  Future<void> syncReminder(ProgressStore p) async {
    if (!_ready || !_supported) return;
    await _plugin.cancel(id: 100);
    if (!p.notifOn) return;
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, 20);
    if (now.isAfter(at)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: 100,
      title: 'Dilge',
      body: p.dailyXp >= p.dailyGoal
          ? 'Bugünkü hedef tamam! Seriyi koru: ${p.streak} gün'
          : 'Günlük hedefin ${p.dailyXp}/${p.dailyGoal} XP — 5 dakikalık bir ders seni bekliyor.',
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(_channelReminder, 'Günlük Hatırlatma',
            importance: Importance.high),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );

    // Weekly summary — Sunday 19:00
    await _plugin.cancel(id: 300);
    var sun = tz.TZDateTime(tz.local, now.year, now.month, now.day, 19);
    while (sun.weekday != DateTime.sunday || sun.isBefore(now)) {
      sun = sun.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id: 300,
      title: 'Haftalık özetin 📊',
      body:
          'Bu hafta ${p.weekXp} puan kazandın, ${p.learnedCount} kelime öğrendin. Devam!',
      scheduledDate: sun,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(_channelReminder,
            'Haftalık Özet',
            importance: Importance.defaultImportance),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  /// "WordBit-lite": word cards as notifications over the next 24h —
  /// they surface on the lock screen too.
  Future<void> syncWordDrops(DatasetService ds, ProgressStore p) async {
    if (!_ready || !_supported) return;
    for (var i = 0; i < 12; i++) {
      await _plugin.cancel(id: 200 + i);
    }
    if (!p.wordNotif || ds.words.isEmpty) return;

    // words near the user's frontier (first uncompleted level area)
    final frontier = p.completedLevels.clamp(0, ds.levels.length - 1);
    final level = ds.levels[frontier];
    final pool = ds.levelWords(level);
    final rng = Random();
    final now = tz.TZDateTime.now(tz.local);

    for (var i = 0; i < 12; i++) {
      final pick = pool[rng.nextInt(pool.length)];
      await _plugin.zonedSchedule(
        id: 200 + i,
        title: pick.word,
        body: pick.zh,
        payload: pick.id,
        scheduledDate: now.add(Duration(hours: (i + 1) * 2)),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(_channelWord, 'Kelime Düşüşü',
              importance: Importance.low,
              showWhen: false,
              actions: [
                AndroidNotificationAction('dilge_know', 'Biliyorum ✓',
                    showsUserInterface: false),
                AndroidNotificationAction('dilge_open', 'Aç',
                    showsUserInterface: true),
              ]),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static const _overlayChannel = MethodChannel('bilge/overlay');

  /// Lockscreen overlay service: push a word pool + start/stop service.
  Future<void> syncOverlay(DatasetService ds, ProgressStore p) async {
    if (!_isAndroid) return;
    try {
      if (!p.overlayOn) {
        await _overlayChannel.invokeMethod('stop');
        return;
      }
      final frontier = p.completedLevels.clamp(0, ds.levels.length - 1);
      final words = ds
          .levelWords(ds.levels[frontier])
          .take(40)
          .map((w) => '${w.word}|${w.zh}')
          .toList();
      await _overlayChannel
          .invokeMethod('updateWords', {'words': words});
      await _overlayChannel.invokeMethod('start');
    } catch (_) {}
  }

  /// Android home-screen widget: streak / XP / due + a frontier word.
  Future<void> syncWidget(DatasetService ds, ProgressStore p) async {
    if (!_isAndroid) return;
    try {
      final frontier = p.completedLevels.clamp(0, ds.levels.length - 1);
      final words = ds.levelWords(ds.levels[frontier]);
      final w = words[Random().nextInt(words.length)];
      await HomeWidget.saveWidgetData('word', '${w.word} — ${w.zh}');
      await HomeWidget.saveWidgetData(
          'stats', '${p.streak} gün seri • ${p.xp} puan • ${p.dueCount} tekrar');
      await HomeWidget.updateWidget(androidName: 'WordWidgetProvider');
    } catch (_) {
      // widget not added — fine
    }
  }
}
