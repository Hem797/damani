// ملخص الشهر للمشاركة: أرقام صحيحة، وتقدر تخفي المبالغ، وما فيه أسماء محلات ولا اسمك.
import 'package:damani/data/month_summary.dart';
import 'package:damani/data/share_card.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/month_summary_screen.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

var _n = 0;
Expense _e(double amount, String category, DateTime date) => Expense(id: 'm${_n++}', amount: amount, merchant: 'متجر سري', category: category, date: date);

void main() {
  final month = DateTime(2026, 11);
  final items = [
    _e(500, 'بقالة', DateTime(2026, 11, 2)),
    _e(300, 'مطاعم وقهوة', DateTime(2026, 11, 3)),
    _e(100, 'صحة', DateTime(2026, 11, 4)),
    _e(100, 'ترفيه', DateTime(2026, 11, 5)),
    _e(200, 'بقالة', DateTime(2026, 11, 30, 23, 59)),
    _e(1600, 'تسوق', DateTime(2026, 10, 9)),
    _e(999, 'تسوق', DateTime(2026, 12, 1)),
  ];

  test('المجموع وأكبر ثلاث فئات والمقارنة', () {
    final s = MonthSummary.of(items, month)!;
    expect(s.total, 1200);
    expect(s.top.map((c) => c.$1), ['بقالة', 'مطاعم وقهوة', 'صحة']);
    expect(s.top.first.$2, closeTo(700 / 1200, 0.001));
    expect(s.change, -25);
  });

  test('أول شهر بدون مقارنة، وشهر بدون مصاريف ما له ملخص', () {
    expect(MonthSummary.of(items, DateTime(2026, 10))!.change, isNull);
    expect(MonthSummary.of(items, DateTime(2026, 9)), isNull);
  });

  testWidgets('البطاقة تتحول صورة، وإخفاء المبالغ يشيلها كلها، وبدون أسماء المحلات', (tester) async {
    await loadAppFonts();
    tester.view
      ..physicalSize = const Size(390, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.login(email: '', name: 'اسم خاص');
    for (final e in items) {
      store.addExpense(e);
    }
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: Directionality(textDirection: TextDirection.rtl, child: MonthSummaryScreen(month: month))));
    await tester.pump(const Duration(milliseconds: 300));
    Finder inCard(String t) => find.descendant(of: find.byType(MonthSummaryCard), matching: find.textContaining(t, findRichText: true));
    expect(inCard('1,200'), findsOneWidget);
    expect(inCard('نوفمبر'), findsWidgets);
    expect(inCard('بـ25%'), findsOneWidget);
    expect(inCard('متجر سري'), findsNothing);
    expect(inCard('اسم خاص'), findsNothing);
    await tester.tap(find.text('إخفاء المبالغ'));
    await tester.pump();
    expect(inCard('1,200'), findsNothing);
    expect(inCard('ر.س'), findsNothing);
    expect(inCard('58%'), findsOneWidget);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(home: Center(child: RepaintBoundary(key: key, child: MonthSummaryCard(summary: MonthSummary.of(items, month)!)))));
    final png = await tester.runAsync(() => ShareCard.capture(key));
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    expect(tester.takeException(), isNull);
  });
}
