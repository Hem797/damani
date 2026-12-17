import 'package:flutter/services.dart';

import 'store.dart';

/// وش صار لما طلبنا إذن الرسائل.
enum SmsPermission { granted, denied, blocked }

/// التسجيل التلقائي لرسائل البنك على أندرويد (MainActivity.kt و BankSmsReceiver.kt).
/// على الآيفون ما فيه إذن مثله: أبل ما تسمح لأي تطبيق يقرا الرسائل، فنستخدم «الاختصارات».
class AutoSms {
  AutoSms._();

  static const _channel = MethodChannel('damani/sms');

  static Future<T?> _call<T>(String method) async {
    try {
      return await _channel.invokeMethod<T>(method);
    } on MissingPluginException {
      return null; // مو أندرويد
    } on PlatformException {
      return null;
    }
  }

  /// هذي النسخة فيها إذن الرسائل، والجهاز يستقبل SMS؟
  static Future<bool> supported() async => await _call<bool>('supported') ?? false;

  static Future<bool> granted() async => await _call<bool>('granted') ?? false;

  /// شغّال فعلًا: المستخدم شغّله، والإذن لسا موجود (ممكن يسحبه من إعدادات الجوال).
  static Future<bool> active() async => store.autoSms && await granted();

  /// ينادى **بعد** ما يوافق المستخدم على الإفصاح (شرط Google Play: الشرح قبل نافذة الإذن).
  static Future<SmsPermission> enable() async {
    final r = switch (await _call<String>('request')) {
      'granted' => SmsPermission.granted,
      'blocked' => SmsPermission.blocked,
      _ => SmsPermission.denied,
    };
    await store.setAutoSms(r == SmsPermission.granted);
    return r;
  }

  static Future<void> disable() => store.setAutoSms(false);

  static Future<bool> openSettings() async => await _call<bool>('openSettings') ?? false;

  /// رسالة شراء وصلت وضماني مفتوح.
  static void onArrived(void Function() f) => _channel.setMethodCallHandler((call) async {
        if (call.method == 'arrived') f();
      });
}
