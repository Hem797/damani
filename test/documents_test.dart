// مواعيد الوثائق: النوع والتاريخ بس (بدون أرقام)، وتنبيهات مثل الضمان، وتنحفظ في الحساب.
import 'package:damani/data/backup.dart';
import 'package:damani/data/cloud.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/reminders.dart';
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_cloud.dart';
import 'test_fonts.dart';

OfficialDoc _d(String id, int days, {String kind = 'جواز السفر'}) => OfficialDoc(id: id, kind: kind, expires: DateTime(today.year, today.month, today.day + days));

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store
      ..removeSamples()
      ..login(email: '', name: 'علي');
  });

  test('تنحفظ وتتعدل وتنحذف، والأقرب أول', () async {
    store
      ..saveDoc(_d('1', 200))
      ..saveDoc(_d('2', 20, kind: 'الهوية'));
    expect(store.docs.map((d) => d.id), ['2', '1']);
    store.saveDoc(_d('1', 5));
    await store.load();
    expect(store.docs.map((d) => (d.id, d.daysLeft)), [('1', 5), ('2', 20)]);
    store.removeDoc('1');
    expect(store.docs.single.id, '2');
  });

  test('ما ينحفظ إلا النوع والتاريخ', () => expect(_d('1', 5).toJson().keys, ['id', 'kind', 'expires']));

  test('تنبيهات قبل 30 و7 أيام ويوم، والضغط عليها يفتح شاشة الوثائق', () {
    final plan = Reminders.plan(const [], docs: [_d('1', 60)], now: today);
    expect(plan.map((r) => r.$1.difference(today).inDays), [30, 53, 59]);
    expect(plan.first.$2, contains('جواز السفر'));
    expect(plan.map((r) => r.$4).toSet(), {Routes.documents});
    expect(Reminders.plan(const [], docs: [_d('1', -3)], now: today), isEmpty);
  });

  test('تطلع في الإشعارات إذا قربت أو انتهت', () {
    store
      ..saveDoc(_d('1', 200))
      ..saveDoc(_d('2', 6, kind: 'الهوية'))
      ..saveDoc(_d('3', -1, kind: 'رخصة القيادة'));
    final n = store.notices.where((n) => n.kind == NoticeKind.document).map((n) => n.title).toList();
    expect(n, hasLength(2));
    expect(n.join(), allOf(contains('الهوية'), contains('رخصة القيادة')));
  });

  group('الحساب', () {
    late TestDb db;
    setUp(() {
      db = TestDb();
      Cloud.instance.attach(MockFirebaseAuth(mockUser: MockUser(uid: 'u1', email: 'ali@example.com', displayName: 'علي')), db);
    });
    tearDown(Cloud.instance.signOut);
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 1400));

    test('ترتفع وتنزل وتنحذف، ومن جوال ثاني', () async {
      store.saveDoc(_d('1', 100));
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      expect(await db.ids('users/u1/documents'), {'1'});
      store.removeDoc('1');
      await settle();
      expect(await db.ids('users/u1/documents'), isEmpty);
      await db.doc('users/u1/documents/2').set(_d('2', 50).toJson());
      await db.doc('users/u1/documents/bad').set({'id': 'bad', 'kind': 'x', 'expires': 'مو تاريخ'});
      await Cloud.instance.pull();
      expect(store.docs.map((d) => d.id), ['2']);
      expect(await db.ids('users/u1/documents'), {'2', 'bad'});
    });

    test('جوال جديد ما في حسابه إلا وثيقة: تنزل بدل التجريبي', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      await db.doc('users/u1/documents/2').set(_d('2', 50).toJson());
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      expect(store.docs.single.id, '2');
      expect(store.products, isEmpty);
    });

    test('حذف الحساب يحذفها، و«حذف كل الفواتير» ما يلمسها، والخروج يمسحها من الجوال', () async {
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      store.saveDoc(_d('1', 100));
      store.clearAll();
      expect(store.docs, hasLength(1));
      await settle();
      expect(await db.ids('users/u1/documents'), {'1'});
      await Cloud.instance.deleteAccount('secret123');
      expect(await db.ids('users/u1/documents'), isEmpty);
      await store.wipeDevice();
      expect(store.docs, isEmpty);
      await store.load();
      expect(store.docs, isEmpty);
    });
  });

  test('النسخة الاحتياطية: معها، والقديمة بدونها ما تمسحها، والملف المعدّل ينرفض', () {
    store.saveDoc(_d('1', 100));
    final data = store.backupData();
    expect(Backup.validate(data), isNull);
    store
      ..removeDoc('1')
      ..restoreBackup(data, (_) => null);
    expect(store.docs.single.id, '1');
    store.restoreBackup({'products': <Object>[]}, (_) => null);
    expect(store.docs.single.id, '1');
    for (final bad in <Object>[
      'x',
      [1],
      [{'id': '../x', 'kind': 'الإقامة', 'expires': '2027-01-01'}],
      [{'id': '1', 'kind': 'hack', 'expires': '2027-01-01'}],
      [{'id': '1', 'kind': 'الإقامة', 'expires': 'x'}],
    ]) {
      expect(Backup.validate({...data, 'documents': bad}), isNotNull, reason: '$bad');
    }
  });

  test('«الهوية» بدال «الإقامة»، والإقامة المحفوظة من قبل تنعرض هوية', () {
    expect(OfficialDoc.kinds, allOf(contains('الهوية'), isNot(contains('الإقامة'))));
    final old = OfficialDoc.fromJson({'id': '1', 'kind': 'الإقامة', 'expires': '2027-01-01'});
    expect(old.kind, 'الهوية');
    expect(old.toJson()['kind'], 'الهوية');
  });

  testWidgets('يضيف وثيقة من حسابي، وتطلع بالأيام الباقية، ويحذفها', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.profile, (_) => false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.scrollUntilVisible(find.text('مواعيد وثائقي'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('مواعيد وثائقي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة وثيقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الهوية'));
    await tester.tap(find.text('تاريخ الانتهاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حسنًا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(store.docs.single.kind, 'الهوية');
    expect(find.text('الهوية'), findsOneWidget);
    expect(find.text('الإقامة'), findsNothing);
    await tester.tap(find.text('الهوية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();
    expect(store.docs, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
