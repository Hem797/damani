// الميزانية الشهرية: تنحفظ في الحساب، وتنبّه مرة عند 80% ومرة عند 100%.
import 'package:damani/data/backup.dart';
import 'package:damani/data/cloud.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/reminders.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/expenses_screen.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_cloud.dart';
import 'test_fonts.dart';

var _n = 0;
Expense _e(double amount, {DateTime? date}) => Expense(id: 'e${_n++}', amount: amount, merchant: 'PANDA', category: 'بقالة', date: date ?? DateTime.now());

void main() {
  late List<int> alerts;
  setUpAll(loadAppFonts);
  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.removeSamples();
    alerts = [];
    Reminders.onBudget = (level, _, __) => alerts.add(level);
  });
  tearDown(() => Reminders.onBudget = Reminders.showBudget);

  test('تنبيه عند 80% وعند 100%، وكل واحد مرة بالشهر حتى لو انفتح التطبيق من جديد', () async {
    store.setBudget(1000);
    store.addExpense(_e(799));
    expect(alerts, isEmpty);
    store.addExpense(_e(1));
    expect(alerts, [80]);
    store.addExpense(_e(50));
    await store.load();
    store.addExpense(_e(50));
    expect(alerts, [80]);
    store.addExpense(_e(100));
    store.addExpense(_e(500));
    expect(alerts, [80, 100]);
  });

  test('عملية كبيرة تتعدى الحدين: تنبيه واحد، ومصاريف الشهر اللي راح ما تنحسب', () {
    store.setBudget(1000);
    store.addExpense(_e(5000, date: DateTime(today.year, today.month - 1, 15)));
    expect(alerts, isEmpty);
    store.addExpense(_e(1200));
    expect(alerts, [100]);
    expect(store.budgetUsed, 1.2);
  });

  test('حدد ميزانية وهو متعديها: ما ينبهه على شي شايفه قدامه، ولو رفعها ينبهه من جديد', () {
    store.addExpense(_e(900));
    store.setBudget(1000);
    store.addExpense(_e(1));
    expect(alerts, isEmpty);
    store.setBudget(2000);
    store.addExpense(_e(700));
    expect(alerts, [80]);
  });

  test('بدون ميزانية ولا شي يطلع، والقيم الغلط ما تنقبل', () {
    store.addExpense(_e(9000));
    expect((store.budget, store.budgetUsed), (null, null));
    expect(alerts, isEmpty);
    for (final bad in [0.0, -5.0, double.nan, double.infinity, 2000000.0]) {
      store.setBudget(bad);
      expect(store.budget, isNull, reason: '$bad');
    }
  });

  test('تطلع في الإشعارات داخل التطبيق', () {
    store
      ..setBudget(1000)
      ..addExpense(_e(850));
    expect(store.notices.where((n) => n.kind == NoticeKind.budget).single.title, contains('80%'));
    store.addExpense(_e(850));
    expect(store.notices.where((n) => n.kind == NoticeKind.budget).single.body, contains('700'));
  });

  group('الحساب', () {
    late TestDb db;
    setUp(() {
      db = TestDb();
      Cloud.instance.attach(MockFirebaseAuth(mockUser: MockUser(uid: 'u1', email: 'ali@example.com', displayName: 'علي')), db);
    });
    tearDown(Cloud.instance.signOut);
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 1400));
    Future<void> signIn() => Cloud.instance.signIn('ali@example.com', 'secret123');

    test('ترتفع وتتغير وتنشال، والاسم ما ينلمس', () async {
      await signIn();
      store.setBudget(3000);
      await settle();
      expect((await db.read('users/u1'))?['budget'], 3000);
      expect((await db.read('users/u1'))?['name'], isNotNull);
      expect(Cloud.instance.pending, isFalse);
      store.setBudget(null);
      await settle();
      expect((await db.read('users/u1'))!.containsKey('budget'), isFalse);
      expect(Cloud.instance.pending, isFalse);
    });

    test('جوال جديد: تنزل من الحساب حتى لو ما عنده فواتير', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      await db.doc('users/u1').set({'name': 'علي', 'budget': 2500});
      await signIn();
      expect(store.budget, 2500);
    });

    test('حددها قبل ما يسجّل وهو على البيانات التجريبية: ترتفع مع أول فاتورة', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.setBudget(1500);
      await signIn();
      expect(store.budget, 1500);
      store.addExpense(_e(10));
      await settle();
      expect((await db.read('users/u1'))?['budget'], 1500);
    });

    test('شالها من جوال ثاني: تنشال هنا، وقيمة خربانة من السحابة ما تنقبل', () async {
      await signIn();
      store.setBudget(3000);
      await settle();
      await db.doc('users/u1').set({'name': 'علي'});
      await Cloud.instance.pull();
      expect(store.budget, isNull);
      await db.doc('users/u1').set({'name': 'علي', 'budget': 'hack'});
      await Cloud.instance.pull();
      expect(store.budget, isNull);
    });

    test('الخروج يمسحها من الجوال وتبقى في الحساب', () async {
      await signIn();
      store.setBudget(3000);
      await settle();
      await Cloud.instance.signOut();
      await store.wipeDevice(); // نفس زر «تسجيل الخروج»
      expect(store.budget, isNull);
      expect((await db.read('users/u1'))?['budget'], 3000);
    });
  });

  test('النسخة الاحتياطية: تنحفظ معها، ونسخة قديمة بدونها ما تمسحها، والقيمة الغلط تنرفض', () {
    store.setBudget(1200);
    final data = store.backupData();
    expect((data['user'] as Map)['budget'], 1200);
    expect(Backup.validate(data), isNull);
    store
      ..setBudget(99)
      ..restoreBackup(data, (_) => null);
    expect(store.budget, 1200);
    store.restoreBackup({'products': <Object>[]}, (_) => null);
    expect(store.budget, 1200);
    expect(Backup.validate({...data, 'user': {'name': 'a', 'budget': 'x'}}), isNotNull);
  });

  testWidgets('يحددها من شاشة المصاريف، ويشوف الباقي، ويشيلها', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.addExpense(_e(750));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: const Directionality(textDirection: TextDirection.rtl, child: ExpensesScreen())));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('حدد ميزانية الشهر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1000');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(store.budget, 1000);
    expect(find.textContaining('باقي 250'), findsOneWidget);
    await tester.tap(find.textContaining('باقي 250'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شيل الميزانية'));
    await tester.pumpAndSettle();
    expect(store.budget, isNull);
    expect(tester.takeException(), isNull);
  });
}
