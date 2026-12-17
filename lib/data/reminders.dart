import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../theme/app_theme.dart' show fmt;
import 'models.dart';

/// تنبيهات النظام (تظهر حتى لو التطبيق مقفل): قبل انتهاء الضمان وقبل نهاية مهلة الاسترجاع.
class Reminders {
  Reminders._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Timer? _debounce;

  /// يُستدعى عند الضغط على تنبيه، ويستلم رقم المنتج أو مسار الشاشة.
  static void Function(String payload)? onOpen;

  /// رقم المنتج (أو مسار الشاشة) إذا انفتح التطبيق من تنبيه.
  static String? launchPayload;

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
      if (launch?.didNotificationLaunchApp ?? false) launchPayload = launch!.notificationResponse?.payload;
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

  /// قائمة التنبيهات المستقبلية للمنتجات والوثائق (وقت، عنوان، نص، رقم المنتج أو مسار الشاشة).
  static List<(DateTime, String, String, String)> plan(List<Product> products, {List<OfficialDoc> docs = const [], DateTime? now}) {
    final n = now ?? DateTime.now();
    final out = <(DateTime, String, String, String)>[];
    for (final doc in docs) {
      for (final d in OfficialDoc.reminders) {
        final at = DateTime(doc.expires.year, doc.expires.month, doc.expires.day - d, 9);
        if (at.isAfter(n)) out.add((at, docTitle(doc, d), tr('جددها قبل ${fmtDate(doc.expires)}.', 'Renew it before ${fmtDate(doc.expires)}.'), documentsPayload));
      }
    }
    for (final p in products) {
      if (p.status == WarrantyStatus.expired) continue;
      for (final d in p.reminders) {
        final at = DateTime(p.ends.year, p.ends.month, p.ends.day - d, 9);
        if (at.isAfter(n)) {
          out.add((at, tr('ضمان ${p.name} ينتهي بعد ${daysWord(d)}', '${p.name}: warranty ends in ${daysWord(d)}'), tr('${p.store} — إذا فيه أي مشكلة اطلب الصيانة قبل ${fmtDate(p.ends)}.', '${p.store} — if anything’s wrong, request a repair before ${fmtDate(p.ends)}.'), p.id));
        }
      }
      if (p.returnDays > 0) {
        // آخر يوم للاسترجاع = يوم الشراء + المدة - 1
        final last = DateTime(p.purchased.year, p.purchased.month, p.purchased.day + p.returnDays - 1, 10);
        // قبل نهاية المهلة بيومين (لو المهلة أطول من يومين)
        if (p.returnDays > 2) {
          final before = DateTime(last.year, last.month, last.day - 2, 10);
          if (before.isAfter(n)) {
            out.add((before, tr('باقي يومين على مهلة استرجاع ${p.name}', '2 days left to return ${p.name}'), tr('آخر يوم ${fmtDate(last)}. إذا ما ناسبك المنتج رجّعه لـ ${p.store} قبلها.', 'The last day is ${fmtDate(last)}. If it’s not right for you, return it to ${p.store} before then.'), p.id));
          }
        }
        if (last.isAfter(n)) out.add((last, tr('آخر يوم لاسترجاع ${p.name}', 'Last day to return ${p.name}'), tr('إذا ما ناسبك المنتج ترجعه اليوم لـ ${p.store}.', 'If it’s not right for you, return it to ${p.store} today.'), p.id));
      }
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out.take(50).toList(); // iOS يسمح بـ 64 تنبيه مجدول كحد أقصى
  }

  /// يعيد جدولة كل التنبيهات (مع تأخير بسيط عشان ما يتكرر مع كل تعديل).
  static void reschedule(List<Product> products, List<OfficialDoc> docs) {
    if (!supported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => _schedule(plan(products, docs: docs)));
  }

  static String docTitle(OfficialDoc d, int days) => days == 0 ? tr('${label(d.kind)}: آخر يوم اليوم', '${label(d.kind)} expires today') : tr('${label(d.kind)}: باقي ${daysWord(days)} على الانتهاء', '${label(d.kind)} expires in ${daysWord(days)}');

  static String budgetTitle(int level) => level >= 100 ? tr('خلصت ميزانية الشهر', 'You’ve used this month’s budget') : tr('وصلت $level% من ميزانية الشهر', 'You’ve used $level% of this month’s budget');

  /// وصل حد من ميزانيته. متغير عشان الاختبارات.
  static void Function(int level, double spent, double budget) onBudget = showBudget;

  static const _budgetId = 99998;

  /// مسارات الشاشات: الضغط على التنبيه يفتحها (المنتجات ترسل رقمها بدل المسار).
  static const expensesPayload = '/expenses', documentsPayload = '/documents';

  static Future<void> showBudget(int level, double spent, double budget) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: _budgetId,
        title: budgetTitle(level),
        body: tr('صرفت ${fmt(spent)} من ${fmt(budget)} ر.س.', 'You’ve spent ${fmt(spent)} of ${fmt(budget)} SAR.'),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails('budget', tr('الميزانية', 'Budget'), channelDescription: tr('تنبيه لما تقرب من ميزانية الشهر أو تتعداها', 'Alerts when you get close to or go over your monthly budget'), importance: Importance.high, priority: Priority.high, visibility: NotificationVisibility.private),
          iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentSound: true),
        ),
        payload: expensesPayload,
      );
    } catch (e) {
      debugPrint('Reminders.budget failed: ${e.runtimeType}');
    }
  }

  /// رقم ثابت لإشعار التجربة (بعيد عن أرقام التنبيهات الحقيقية).
  static const testId = 99999;

  /// محتوى إشعار التجربة: نفس شكل تنبيه حقيقي لأقرب منتج ضمانه بيخلص.
  static (String, String, String?) testContent(List<Product> products) {
    final active = products.where((p) => p.daysLeft >= 0).toList()..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
    if (active.isEmpty) return (tr('ضماني', 'Damani'), tr('هذا مثال على تنبيه الضمان: ننبهك قبل ما يخلص ضمان منتجاتك.', 'This is a sample reminder: we’ll let you know before your warranties end.'), null);
    final p = active.first;
    return (tr('ضمان ${p.name} ينتهي بعد ${daysWord(p.daysLeft)}', '${p.name}: warranty ends in ${daysWord(p.daysLeft)}'), tr('إذا فيه أي مشكلة اطلب الصيانة من ${p.store} قبل ${fmtDate(p.ends)}.', 'If anything’s wrong, request a repair from ${p.store} before ${fmtDate(p.ends)}.'), p.id);
  }

  /// private: على شاشة القفل ما يبان اسم المنتج والمتجر (يبان بعد فتح الجوال).
  static AndroidNotificationDetails get _channel => AndroidNotificationDetails('warranty', tr('تذكير الضمان', 'Warranty reminders'), channelDescription: tr('تنبيه قبل انتهاء الضمان ومهلة الاسترجاع', 'Alerts before a warranty or return period ends'), importance: Importance.high, priority: Priority.high, visibility: NotificationVisibility.private);

  /// يرسل إشعار تجربة بعد [delay] — عشان تشوف شكله برا التطبيق (اقفل الجوال أو اطلع للرئيسية).
  static Future<bool> sendTest(List<Product> products, {Duration delay = const Duration(seconds: 10)}) async {
    if (!supported || !_ready) return false;
    await requestPermission();
    final (title, body, productId) = testContent(products);
    try {
      await _plugin.zonedSchedule(
        id: testId,
        scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
        notificationDetails: NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentSound: true),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: productId,
      );
      return true;
    } catch (e) {
      debugPrint('Reminders.sendTest failed: ${e.runtimeType}');
      return false;
    }
  }

  /// عند الخروج أو حذف الحساب: كل التنبيهات المجدولة، واللي ظاهرة الحين في مركز الإشعارات (فيها أسماء منتجاته).
  static Future<void> wipe() async {
    _debounce?.cancel();
    launchPayload = null;
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Reminders.wipe failed: ${e.runtimeType}');
    }
  }

  static Future<void> _schedule(List<(DateTime, String, String, String)> plan) async {
    if (!_ready) return;
    try {
      // نلغي التنبيهات القديمة (وإشعار التجربة يبقى لو كان ينتظر)
      for (final r in await _plugin.pendingNotificationRequests()) {
        if (r.id != testId) await _plugin.cancel(id: r.id);
      }
      final details = NotificationDetails(
        android: _channel,
        iOS: DarwinNotificationDetails(),
      );
      var id = 0;
      for (final (at, title, body, payload) in plan) {
        try {
          await _plugin.zonedSchedule(
            id: id++,
            scheduledDate: tz.TZDateTime.from(at, tz.local),
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            title: title,
            body: body,
            payload: payload,
          );
        } catch (e) {
          debugPrint('Reminders.schedule one failed: ${e.runtimeType}'); // واحد فشل: الباقي ينجدول
        }
      }
    } catch (e) {
      debugPrint('Reminders.schedule failed: ${e.runtimeType}');
    }
  }
}
