// كشف الاشتراكات: مبلغ يتكرر كل شهر من نفس المحل. اللي يشتري منه كل يوم مو اشتراك.
import 'package:damani/data/store.dart';
import 'package:damani/data/subscriptions.dart';
import 'package:damani/screens/subscriptions_screen.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

var _n = 0;
Expense _e(String merchant, double amount, DateTime date, {String category = 'فواتير واشتراكات'}) => Expense(id: 's${_n++}', amount: amount, merchant: merchant, category: category, date: date);

/// [count] دفعات شهرية آخرها [last].
List<Expense> _monthly(String merchant, double amount, DateTime last, int count, {String category = 'فواتير واشتراكات'}) =>
    [for (var i = 0; i < count; i++) _e(merchant, amount, DateTime(last.year, last.month - i, last.day, 10), category: category)];

void main() {
  final now = DateTime(2026, 12, 17, 12);
  List<Subscription> detect(List<Expense> e, {Set<String> hidden = const {}}) => Subscriptions.detect(e, now: now, hidden: hidden);

  test('شهرين ورا بعض من محل اشتراكات، ومجموعها', () {
    final s = detect([..._monthly('NETFLIX.COM', 49, DateTime(2026, 12, 5), 2), ..._monthly('STC', 138, DateTime(2026, 12, 10), 4)]);
    expect(s.map((x) => (x.merchant, x.amount, x.next)), [('STC', 138, DateTime(2027, 1, 10)), ('NETFLIX.COM', 49, DateTime(2027, 1, 5))]);
    expect(Subscriptions.total(s), 187);
  });

  test('محل عادي يحتاج ثلاث دفعات (مثل النادي)', () {
    expect(detect(_monthly('FITNESS TIME', 299, DateTime(2026, 12, 1), 2, category: 'أخرى')), isEmpty);
    expect(detect(_monthly('FITNESS TIME', 299, DateTime(2026, 12, 1), 3, category: 'أخرى')), hasLength(1));
  });

  test('قهوة كل يوم بنفس السعر مو اشتراك، ولا دفعة وحدة، ولا محل غير معروف', () {
    expect(detect([for (var i = 0; i < 70; i++) _e('HALF MILLION', 15, now.subtract(Duration(days: i)), category: 'مطاعم وقهوة')]), isEmpty);
    expect(detect([_e('NETFLIX.COM', 49, now)]), isEmpty);
    expect(detect(_monthly(Expense.unknownMerchant, 49, DateTime(2026, 12, 5), 5)), isEmpty);
  });

  test('اشتراك وقف من زمان ما ينحسب، وتغيّر بسيط بالسعر ما يأثر، ونعرض آخر سعر', () {
    expect(detect(_monthly('NETFLIX.COM', 49, DateTime(2026, 10, 5), 5)), isEmpty);
    final s = detect([_e('STC', 138, DateTime(2026, 11, 10)), _e('STC', 143.5, DateTime(2026, 12, 10))]);
    expect(s.single.amount, 143.5);
  });

  test('اشتراكين من نفس المحل بسعرين (مثل أبل)، والاسم بحروف مختلفة', () {
    expect(detect([..._monthly('APPLE.COM/BILL', 11.99, DateTime(2026, 12, 3), 3), ..._monthly('Apple.com/bill', 39.99, DateTime(2026, 12, 9), 3)]), hasLength(2));
  });

  test('نهاية الشهر: اشتراك يوم 31 موعده الجاي آخر يوم في الشهر', () {
    final s = Subscriptions.detect([_e('NETFLIX.COM', 49, DateTime(2026, 12, 31)), _e('NETFLIX.COM', 49, DateTime(2027, 1, 31))], now: DateTime(2027, 2, 2));
    expect(s.single.next, DateTime(2027, 2, 28));
  });

  group('التطبيق', () {
    setUpAll(loadAppFonts);
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.removeSamples();
      final t = DateTime.now();
      for (final i in [0, 30, 60]) {
        store.addExpense(_e('NETFLIX.COM', 49, t.subtract(Duration(days: i))));
      }
    });

    test('«مو اشتراك» تنحفظ، والخروج ينساها', () async {
      expect(store.subscriptions, hasLength(1));
      store.hideSubscription(store.subscriptions.single.key);
      expect(store.subscriptions, isEmpty);
      await store.load();
      expect(store.subscriptions, isEmpty);
      await store.wipeDevice();
      expect((await SharedPreferences.getInstance()).getStringList('notSubscriptions'), isNull);
    });

    testWidgets('الشاشة: المجموع بالشهر وبالسنة، و«مو اشتراك» يشيله', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: const Directionality(textDirection: TextDirection.rtl, child: SubscriptionsScreen())));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('588'), findsOneWidget);
      expect(find.text('NETFLIX.COM'), findsOneWidget);
      await tester.tap(find.byTooltip('مو اشتراك'));
      await tester.pumpAndSettle();
      expect(find.text('NETFLIX.COM'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
