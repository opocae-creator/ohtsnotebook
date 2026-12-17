import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models.dart';

/// 일정 알림. 앱이 꺼져 있어도 정한 시각에 화면 위로 알림이 뜬다.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// 알림을 눌렀을 때 일정 아이디를 받는다.
  void Function(String scheduleId)? onOpen;

  /// iOS는 앱마다 예약 알림을 64개까지만 받아 준다.
  static const _limit = 60;

  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'schedule',
      '일정 알림',
      channelDescription: '등록한 일정을 미리 알려 줍니다.',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      // 잠금 화면에서는 내용을 가린다.
      visibility: NotificationVisibility.private,
    ),
    iOS: DarwinNotificationDetails(
      // 앱을 보고 있을 때는 앱 안의 팝업이 대신 뜬다.
      presentAlert: false,
      presentBanner: false,
      presentList: true,
      presentSound: true,
    ),
  );

  /// 알림을 눌러서 앱이 켜졌다면 그 일정의 아이디를 돌려준다.
  Future<String?> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_oht'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final id = response.payload;
        if (id != null) onOpen?.call(id);
      },
    );
    _ready = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch == null || !launch.didNotificationLaunchApp) return null;
    return launch.notificationResponse?.payload;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// 알림 권한을 묻는다. 이미 허용했으면 묻지 않고 true를 돌려준다.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _android?.requestNotificationsPermission() ?? false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
  }

  List<Schedule>? _pending;
  bool _running = false;

  /// 예약된 알림을 지금 일정에 맞춰 새로 만든다.
  Future<void> reschedule(List<Schedule> schedules) async {
    if (!_ready) return;
    _pending = schedules;
    if (_running) return;
    _running = true;
    try {
      while (_pending != null) {
        final next = _pending!;
        _pending = null;
        await _apply(next);
      }
    } catch (error) {
      debugPrint('알림 예약 실패: $error');
    } finally {
      _running = false;
    }
  }

  Future<void> _apply(List<Schedule> schedules) async {
    await _plugin.cancelAllPendingNotifications();
    final now = DateTime.now().add(const Duration(seconds: 2));
    final upcoming =
        schedules.where((s) => s.remindAt?.isAfter(now) ?? false).toList()
          ..sort((a, b) => a.remindAt!.compareTo(b.remindAt!));
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    var id = 1;
    for (final s in upcoming.take(_limit)) {
      await _plugin.zonedSchedule(
        id: id++,
        title: s.title,
        body: '${formatDate(s.start)} ${formatTime(s.start)}',
        // 절대 시각(UTC)으로 넘기므로 기기 시간대와 관계없이 정확하다.
        scheduledDate: tz.TZDateTime.from(s.remindAt!, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: s.id,
      );
    }
  }
}
