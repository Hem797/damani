// «ابدأ بفواتيري»: يمسح الفواتير التجريبية بس، وفواتير المستخدم ومصاريفه ما تنلمس.
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

Product _mine() => Product(id: '1700000000000001', name: 'شاشة', store: 'جرير', category: 'إلكترونيات', price: 900, purchased: today, warrantyMonths: 12, addedAt: today);

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });

  test('أول تشغيل: فيه فواتير تجريبية، وبعد المسح ما يبقى شي ولا يرجعون', () async {
    expect(store.hasSamples, isTrue);
    store.removeSamples();
    expect(store.products, isEmpty);
    expect(store.hasSamples, isFalse);
    await store.load();
    expect(store.products, isEmpty);
    expect(store.isDemo, isFalse);
  });

  test('أضاف فاتورته قبل ما يمسح: فاتورته ومصاريفه وطلباتها تبقى، وطلبات التجريبية تروح', () {
    final sample = store.products.first.id;
    expect(DemoData.isDemoId(sample), isTrue);
    store
      ..add(_mine())
      ..addExpense(Expense(id: '17', amount: 20, merchant: 'مقهى', category: 'مطاعم وقهوة', date: today))
      ..addClaim(Claim(id: '18', productId: sample, issue: 'تسريب', description: '', via: 'واتساب', createdAt: today))
      ..addClaim(Claim(id: '19', productId: _mine().id, issue: 'تسريب', description: '', via: 'واتساب', createdAt: today));
    expect(store.hasSamples, isTrue);
    store.removeSamples();
    expect(store.products.map((p) => p.id), [_mine().id]);
    expect(store.claims.map((c) => c.id), ['19']);
    expect(store.expenses, hasLength(1));
  });

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.login(email: '', name: 'علي');
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.home, (_) => false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('الزر في الرئيسية: ضغطة وحدة تمسحها ويختفي', (tester) async {
    await open(tester);
    await tester.tap(find.text('ابدأ بفواتيري'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(store.products, isEmpty);
    expect(find.text('ابدأ بفواتيري'), findsNothing);
    // البطاقة الخضراء تتحدث معها (كانت تبقى على أرقام التجريبية)
    expect(find.text('0 منتج'), findsOneWidget);
    expect(find.text('ما أضفت أي فاتورة للحين'), findsOneWidget);
    await close(tester);
  });

  testWidgets('لو غيّر شي، يسأله قبل المسح', (tester) async {
    store.add(_mine());
    await open(tester);
    await tester.tap(find.text('ابدأ بفواتيري'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(store.hasSamples, isTrue);
    await tester.tap(find.text('امسحها'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(store.products.map((p) => p.id), [_mine().id]);
    await close(tester);
  });

  testWidgets('البطاقة الخضراء تتحدث أول ما تنضاف فاتورة والرئيسية مفتوحة', (tester) async {
    store.removeSamples();
    await open(tester);
    expect(find.text('0 منتج'), findsOneWidget);
    store.add(_mine());
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('منتج واحد'), findsOneWidget);
    await close(tester);
  });

  testWidgets('ما عنده فواتير تجريبية: الزر ما يطلع', (tester) async {
    store
      ..removeSamples()
      ..add(_mine());
    await open(tester);
    expect(find.text('ابدأ بفواتيري'), findsNothing);
    await close(tester);
  });
}
