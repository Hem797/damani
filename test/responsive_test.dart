// الشاشات تزبط على الجوالات الصغيرة والكبيرة والآيباد، وبخط كبير (إعدادات الجوال):
// كل شاشة تنفتح على كل مقاس وما يطلع خطأ «overflow» (محتوى طالع برا الشاشة)، والزر الأساسي ظاهر.
import 'dart:async';

import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:damani/screens/documents_screen.dart';
import 'package:damani/screens/expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sample_data.dart';
import 'test_fonts.dart';


/// مكان الويدجت اللي سبب المشكلة (ملف:سطر) من تفاصيل الخطأ.
String _where(FlutterErrorDetails d) {
  final text = d.toString();
  return RegExp(r'lib/[a-z_/]+\.dart:\d+').firstMatch(text)?.group(0) ?? '?';
}

const _sizes = <String, Size>{
  'iPhone SE (الأصغر)': Size(320, 568),
  'أندرويد صغير': Size(360, 640),
  'iPhone SE 3': Size(375, 667),
  'iPhone 16 Pro': Size(393, 852),
  'iPhone Pro Max': Size(430, 932),
  'آيباد': Size(820, 1180),
};

const _routes = [
  Routes.login,
  Routes.home,
  Routes.invoices,
  Routes.stats,
  Routes.profile,
  Routes.invoiceForm,
  Routes.success,
  Routes.details,
  Routes.claim,
  Routes.tracking,
  Routes.notifications,
  Routes.privacy,
  Routes.onboarding,
  Routes.expenses,
  Routes.documents,
  Routes.subscriptions,
  Routes.monthSummary,
  Routes.emailImport,
  Routes.resale,
];

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load(); // بيانات تجريبية: فواتير وطلبات صيانة
    store.login(email: '', name: 'عبدالرحمن بن عبدالعزيز الشهري'); // اسم طويل
    fillExpensesAndDocs();
  });

  for (final (scale, lang) in [(1.0, 'ar'), (1.3, 'ar'), (1.0, 'en'), (1.3, 'en')]) {
    for (final e in _sizes.entries) {
      testWidgets('${e.key} ${e.value.width.toInt()}×${e.value.height.toInt()} · خط ×$scale · $lang', (tester) async {
        store.setLanguage(lang);
        addTearDown(() => Lang.en = false);
        tester.view.physicalSize = e.value * 3;
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(const DamaniApp());
        await tester.pump(const Duration(seconds: 3)); // شاشة البداية تخلص
        final problems = <String>[];
        final original = FlutterError.onError;
        var current = '';
        FlutterError.onError = (d) => problems.add('$current: ${d.exceptionAsString().split('\n').first} ← ${_where(d)}');
        for (final route in _routes) {
          current = route;
          navigatorKey.currentState!.pushNamedAndRemoveUntil(route, (_) => false);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 800));
        }
        // النوافذ السفلية الجديدة
        for (final sheet in [const BudgetSheet(), const DocumentSheet()]) {
          current = '${sheet.runtimeType}';
          unawaited(showModalBottomSheet<void>(context: navigatorKey.currentContext!, isScrollControlled: true, builder: (_) => sheet));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 800));
          navigatorKey.currentState!.pop();
          await tester.pump(const Duration(milliseconds: 800));
        }
        FlutterError.onError = original;
        expect(problems, isEmpty, reason: problems.toSet().join('\n'));
        // ننظف أي مؤقتات (مثل الرسوم المتحركة)
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }

  testWidgets('الشاشات العريضة: المحتوى بعرض جوال كبير في النص', (tester) async {
    tester.view.physicalSize = const Size(1180, 820) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.home, (_) => false);
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.getSize(find.byType(Navigator).first).width, ResponsiveFrame.maxWidth);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('الخط ما يكبر لين يكسر الشاشة (حد 1.3)', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    late double seen;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => ResponsiveFrame(child: child!),
      home: Builder(builder: (context) {
        seen = MediaQuery.textScalerOf(context).scale(10) / 10;
        return const SizedBox();
      }),
    ));
    expect(seen, ResponsiveFrame.maxText);
  });
}
