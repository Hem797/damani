// شروط المتجرين: لو المستخدم رفض إذن، التطبيق يقول له وش يسوي ويعطيه طريق ثاني.
import 'package:damani/data/device.dart';
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('رفض الكاميرا وقت التصوير: رسالة وزر الإعدادات', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarded': true, 'loggedIn': true});
    await store.load();
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: 'camera_access_denied'));
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));

    expect(await Device.pickImage(ImageSource.camera), isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('الكاميرا مو مسموحة لضماني'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, 'الإعدادات'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('شاشة المسح والكاميرا مرفوضة: الإعدادات أو الإدخال اليدوي، مو فاتورة تجريبية', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    const channel = MethodChannel('dev.steenbakker.mobile_scanner/scanner/method');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async => switch (call.method) {
          'state' => 2, // مرفوض
          'request' => false,
          _ => null,
        });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    navigatorKey.currentState!.pushNamed(Routes.scan);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('اسمح بالكاميرا من الإعدادات'), findsOneWidget);
    expect(find.text('إدخال يدوي بدلًا من المسح'), findsOneWidget);
    expect(find.text('تجربة بالفاتورة التجريبية'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
