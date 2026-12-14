import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// تنبيهات النظام (تظهر حتى لو التطبيق مقفل): قبل انتهاء الضمان وقبل نهاية مهلة الاسترجاع.
class Reminders {
  Reminders._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Timer? _debounce;

  /// يُستدعى عند الضغط على تنبيه، ويستلم رقم المنتج.
  static void Function(String productId)? onOpen;

  /// رقم المنتج إذا انفتح التطبيق من تنبيه.
  static String? launchProductId;

  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> init() async {
    if (!supported) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
        onDidReceiveNotificationResponse: (r) {
          final id = r.payload;
          if (id != null && id.isNotEmpty) onOpen?.call(id);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) launchProductId = launch!.notificationResponse?.payload;
      _ready = true;
    } catch (e) {
      debugPrint('Reminders.init failed: ${e.runtimeType}');
    }
  }

  /// يطلب إذن التنبيهات (أندرويد 13+ و iOS).
  static Future<void> requestPermission() async {
    if (!_ready) return;
    try {
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('Reminders.requestPermission failed: ${e.runtimeType}');
    }
  }

  /// قائمة التنبيهات المستقبلية لكل المنتجات (وقت، عنوان، نص، رقم المنتج).
  static List<(DateTime, String, String, String)> plan(List<Product> products, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final out = <(DateTime, String, String, String)>[];
    for (final p in products) {
      if (p.status == WarrantyStatus.expired) continue;
      for (final d in p.reminders) {
        final at = DateTime(p.ends.year, p.ends.month, p.ends.day - d, 9);
        if (at.isAfter(n)) {
          out.add((at, 'ضمان ${p.name} ينتهي بعد ${daysWord(d)}', '${p.store} — إذا فيه أي مشكلة اطلب الصيانة قبل ${fmtDate(p.ends)}.', p.id));
        }
      }
      if (p.returnDays > 0) {
        // آخر يوم للاسترجاع = يوم الشراء + المدة - 1
        final last = DateTime(p.purchased.year, p.purchased.month, p.purchased.day + p.returnDays - 1, 10);
        // قبل نهاية المهلة بيومين (لو المهلة أطول من يومين)
        if (p.returnDays > 2) {
          final before = DateTime(last.year, last.month, last.day - 2, 10);
          if (before.isAfter(n)) {
            out.add((before, 'باقي يومين على مهلة استرجاع ${p.name}', 'آخر يوم ${fmtDate(last)}. إذا ما ناسبك المنتج رجّعه لـ ${p.store} قبلها.', p.id));
          }
        }
        if (last.isAfter(n)) out.add((last, 'آخر يوم لاسترجاع ${p.name}', 'إذا ما ناسبك المنتج ترجعه اليوم لـ ${p.store}.', p.id));
      }
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out.take(50).toList(); // iOS يسمح بـ 64 تنبيه مجدول كحد أقصى
  }

  /// يعيد جدولة كل التنبيهات (مع تأخير بسيط عشان ما يتكرر مع كل تعديل).
  static void reschedule(List<Product> products) {
    if (!supported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => _schedule(products));
  }

  static Future<void> _schedule(List<Product> products) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      // private: على شاشة القفل ما يبان اسم المنتج والمتجر (يبان بعد فتح الجوال)
      const details = NotificationDetails(
        android: AndroidNotificationDetails('warranty', 'تذكير الضمان', channelDescription: 'تنبيه قبل انتهاء الضمان ومهلة الاسترجاع', importance: Importance.high, priority: Priority.high, visibility: NotificationVisibility.private),
        iOS: DarwinNotificationDetails(),
      );
      var id = 0;
      for (final (at, title, body, productId) in plan(products)) {
        await _plugin.zonedSchedule(
          id: id++,
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
          payload: productId,
        );
      }
    } catch (e) {
      debugPrint('Reminders.schedule failed: ${e.runtimeType}');
    }
  }
}
