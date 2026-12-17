// الدخول والخروج: جلسة قديمة ما تكمل لحالها، والخروج يمسح كل شي ويحذّر قبل ما يضيع تعديل، والانتظار له حد.
import 'dart:async';
import 'dart:io';

import 'package:damani/data/bank_sms.dart';
import 'package:damani/data/cloud.dart';
import 'package:damani/data/image_backup.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:damani/screens/auth_screens.dart';
import 'package:damani/screens/expenses_screen.dart';
import 'package:damani/screens/profile_tab.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_cloud.dart';
import 'test_fonts.dart';

Product _p(String id, String name, {String? invoice}) =>
    Product(id: id, name: name, store: 'متجر', category: 'إلكترونيات', price: 500, purchased: today, warrantyMonths: 12, addedAt: today, invoiceImage: invoice);

class _RefusingAuth extends MockFirebaseAuth {
  var calls = 0;
  @override
  Future<UserCredential> signInWithEmailAndPassword({required String email, required String password}) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 200)); // النت
    throw FirebaseAuthException(code: 'invalid-credential');
  }
}

/// لو علّق شي نعرف بسرعة (الافتراضي 10 دقايق).
const _limit = Timeout(Duration(seconds: 30));

void main() {
  late TestDb db;
  late SpyUser user;
  late MockFirebaseAuth auth;
  late FakeImageStorage storage;
  final cloud = Cloud.instance;

  setUpAll(loadAppFonts);

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    db = TestDb();
    storage = FakeImageStorage();
    user = SpyUser();
    auth = MockFirebaseAuth(mockUser: user);
    Cloud.rateWait = Duration.zero;
  });

  tearDown(() async {
    db.offline = false;
    user.tokenError = null;
    await cloud.signOut(force: true);
  });

  testWidgets('الحسابات انتقلت: شاشة الدخول تفتح على «حساب جديد» بإيميله، وتقول له فواتيره ما تضيع', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store
      ..login(email: 'ali@example.com', name: 'علي')
      ..setOwner('old-uid')
      ..setCloudProject('new-project');
    cloud.attach(auth, db);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: const Directionality(textDirection: TextDirection.rtl, child: LoginScreen())));
    await tester.pump();
    expect(find.text('حساب جديد'), findsOneWidget);
    expect(find.textContaining('فواتيرك اللي على الجوال تنتقل لحسابك'), findsOneWidget);
    expect(find.text('ali@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  group('جلسة باقية من تطبيق انحذف (الآيفون يحتفظ بها)', () {
    Future<MockFirebaseAuth> session() async {
      final a = MockFirebaseAuth(mockUser: user);
      await a.signInWithEmailAndPassword(email: 'ali@example.com', password: 'secret123');
      return a;
    }

    test('تطبيق جديد ما سجّل فيه أحد: الجلسة تنقفل وما تنزل بيانات', () async {
      await db.doc('users/u1/products/r1').set(_p('r1', 'فاتورة المالك القديم').toJson());
      final a = await session();
      await Cloud.dropGhostSession(a);
      expect(a.currentUser, isNull);
      cloud.attach(a, db);
      await cloud.pull();
      expect(store.products.where((p) => p.id == 'r1'), isEmpty);
    });

    test('دخل «بدون حساب»: الجلسة القديمة ما تكمل', () async {
      store.loginAsGuest();
      final a = await session();
      await Cloud.dropGhostSession(a);
      expect(a.currentUser, isNull);
    });

    test('الجلسة لحساب ثاني غير صاحب البيانات: تنقفل', () async {
      store
        ..setOwner('someone-else')
        ..login(email: 'x@example.com');
      final a = await session();
      await Cloud.dropGhostSession(a);
      expect(a.currentUser, isNull);
    });

    test('المستخدم نفسه: يبقى داخل', () async {
      store
        ..setOwner('u1')
        ..login(email: 'ali@example.com');
      final a = await session();
      await Cloud.dropGhostSession(a);
      expect(a.currentUser?.uid, 'u1');
    });

    test('نسخة قديمة ما كانت تسجّل صاحب البيانات: يبقى داخل وينسجل', () async {
      store.login(email: 'ali@example.com');
      final a = await session();
      await Cloud.dropGhostSession(a);
      expect(a.currentUser?.uid, 'u1');
      expect(store.ownerUid, 'u1');
    });
  });

  group('فيه تعديل ما وصل؟', () {
    setUp(() {
      store.clearAll();
      cloud.attach(auth, db);
    });

    test('فتح بدون نت: «كله محفوظ» لو ما تغيّر شي، و«ما وصل» لو عدّل', () async {
      await cloud.signIn('ali@example.com', 'secret123');
      store.add(_p('n1', 'شاشة'));
      await cloud.saveNow();
      expect(cloud.unsaved, isFalse);

      db.offline = true;
      await store.load();
      cloud.attach(auth, db);
      await cloud.pull();
      expect(cloud.pending, isFalse);
      expect(cloud.statusOf('n1'), SaveResult.synced);

      store.update(_p('n1', 'شاشة 27'));
      expect(cloud.pending, isTrue);
      expect(cloud.statusOf('n1'), SaveResult.pending);
    });

    test('جلسة انتهت لحالها وفيها تعديل: لسا نعرف إنه ما وصل', () async {
      await cloud.signIn('ali@example.com', 'secret123');
      store.add(_p('n1', 'شاشة'));
      await cloud.saveNow();
      db.offline = true;
      store.update(_p('n1', 'شاشة 27'));
      db.offline = false;
      user.tokenError = FirebaseAuthException(code: 'user-token-expired');
      await cloud.pull();
      expect(cloud.signedIn, isFalse);
      expect(cloud.unsaved, isTrue);
      // دخل من جديد بنفس الحساب: تعديله يرتفع
      user.tokenError = null;
      await cloud.signIn('ali@example.com', 'secret123');
      expect((await db.read('users/u1/products/n1'))?['name'], 'شاشة 27');
      expect(cloud.unsaved, isFalse);
    });

    test('الحساب انحذف أو انوقف من مكان ثاني: الجلسة تنقفل هنا، وخطأ نت عادي ما يقفلها', () async {
      for (final (error, open) in [
        (FirebaseAuthException(code: 'user-disabled'), false),
        (FirebaseAuthException(code: 'user-not-found'), false),
        (FirebaseAuthException(code: 'internal-error', message: 'An internal error has occurred. [ INVALID_REFRESH_TOKEN ]'), false), // مثل ما رجع من SDK الحقيقي
        (FirebaseAuthException(code: 'network-request-failed'), true),
        (FirebaseAuthException(code: 'internal-error', message: 'An internal error has occurred.'), true),
      ]) {
        user.tokenError = null;
        Limits.resetAll();
        await cloud.signIn('ali@example.com', 'secret123');
        user.tokenError = error;
        await cloud.pull();
        expect(cloud.signedIn, open, reason: '$error');
      }
    });

    test('سجّل دخول والنت انقطع قبل ما ترتفع بياناته الأولى: «ما وصل»', () async {
      store.add(_p('g1', 'فاتورة ضيف'));
      db.offline = true;
      await cloud.signIn('ali@example.com', 'secret123');
      expect(cloud.pending, isTrue);
      expect(cloud.statusOf('g1'), SaveResult.pending);
      db.offline = false;
      await cloud.saveNow();
      expect(cloud.pending, isFalse);
      expect((await db.read('users/u1/products/g1'))?['name'], 'فاتورة ضيف');
    });
  });

  group('حذف الحساب والصور', () {
    late Directory tmp;
    setUp(() async {
      store.clearAll();
      tmp = Directory.systemTemp.createTempSync('damani-session-');
      final attachments = Directory('${tmp.path}/attachments')..createSync();
      ImageFiles.attachmentsDir = () async => attachments;
      final file = File('${attachments.path}/a.jpg')..writeAsBytesSync(List.filled(300, 7));
      cloud.attach(auth, db, images: storage);
      await cloud.signIn('ali@example.com', 'secret123');
      store.add(_p('n1', 'شاشة', invoice: file.path));
      await cloud.saveNow();
      for (var i = 0; i < 60 && (await db.read('users/u1/products/n1'))?['invoiceImageRef'] == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('سيرفر الصور يقول «طلبات كثيرة»: ننتظر ونكمل، وما تبقى صورة', () async {
      const busy = ImageStorageException('rate-limited');
      storage.deleteErrors.addAll([busy, busy, null]);
      await cloud.deleteAccount('secret123');
      expect(storage.files, isEmpty);
      expect(user.deleted, isTrue);
    });

    test('«طلبات كثيرة» على طول: يوقف، والحساب باقي', () async {
      storage.deleteErrors.addAll(List.filled(20, const ImageStorageException('rate-limited')));
      await expectLater(cloud.deleteAccount('secret123'), throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'too-many-requests')));
      expect(user.deleted, isFalse);
    });

    test('سيرفر الصور انشال من الخدمة: حق المستخدم إن حسابه ينحذف', () async {
      storage.deleteErrors.add(const ImageStorageException('not-deployed'));
      await cloud.deleteAccount('secret123');
      expect(user.deleted, isTrue);
      expect(await db.ids('users/u1/products'), isEmpty);
    });

    test('صورة وصلت للسيرفر بس التأكيد ضاع: تنحذف مع فاتورتها', () async {
      final late = File('${tmp.path}/attachments/late.jpg')..writeAsBytesSync(List.filled(300, 7));
      storage.failWith = const ImageStorageException('network');
      store.add(_p('n2', 'مكيف', invoice: late.path));
      await cloud.saveNow();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      storage.files['users/u1/images/late.jpg'] = [1, 2, 3]; // وصلت فعلًا
      storage.failWith = null;
      store.remove('n2');
      await cloud.saveNow();
      for (var i = 0; i < 60 && storage.files.length > 1; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(storage.files.keys, ['users/u1/images/a.jpg']);
    });

    test('الخروج والصور تنزل: الصورة ما تبقى على الجوال', () async {
      await cloud.signOut();
      await store.wipeDevice();
      expect(Directory('${tmp.path}/attachments').existsSync(), isFalse); // الخروج مسح صور الجوال
      Directory('${tmp.path}/attachments').createSync();
      storage.delay = const Duration(milliseconds: 300);
      await cloud.signIn('ali@example.com', 'secret123');
      expect(cloud.imagesRestoring, 1);
      await cloud.signOut();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(Directory('${tmp.path}/attachments').listSync(), isEmpty);
    });

    test('المستخدم عدّل الفاتورة وصورتها تنزل: تعديله ما يضيع', () async {
      await cloud.signOut();
      await store.wipeDevice();
      Directory('${tmp.path}/attachments').createSync();
      storage.delay = const Duration(milliseconds: 300);
      await cloud.signIn('ali@example.com', 'secret123');
      store.update(store.byId('n1')!.copyWith(serial: 'SN-1'));
      for (var i = 0; i < 60 && store.byId('n1')!.invoiceImage == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(store.byId('n1')!.invoiceImage, endsWith('/a.jpg'));
      expect(store.byId('n1')!.serial, 'SN-1');
    });
  });

  test('رسالة كلمة المرور الضعيفة: من سياسة Firebase بعد (آيفون وأندرويد)', () {
    for (final e in [
      FirebaseAuthException(code: 'weak-password'),
      FirebaseAuthException(code: 'password-does-not-meet-requirements'),
      FirebaseAuthException(code: 'unknown', message: 'An internal error has occurred. [ PASSWORD_DOES_NOT_MEET_REQUIREMENTS:Missing password requirements: [Password must contain a numeric character] ]'),
    ]) {
      expect(authMessage(e), contains('8 أحرف'), reason: e.code);
      expect(authMessage(e), contains('رقم'), reason: e.code);
    }
  });

  group('الشاشات', () {
    // مجلد مو موجود: مسح الملفات الحقيقي ما يشتغل والوقت وهمي
    setUp(() => ImageFiles.attachmentsDir = () async => Directory('/damani-no-such-dir'));

    /// ينتظر [f] والوقت وهمي (السحابة الوهمية تحتاج الوقت يمشي).
    Future<void> go(WidgetTester tester, Future<Object?> f) async {
      var done = false;
      unawaited(f.whenComplete(() => done = true));
      for (var i = 0; i < 300 && !done; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(done, isTrue);
    }

    Future<void> profile(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 5200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(false),
        builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Scaffold(body: ProfileTab()),
        routes: {Routes.login: (_) => const Scaffold(body: Text('شاشة الدخول'))},
      ));
      await tester.pump();
    }

    Future<void> wait(WidgetTester tester, [int ms = 400]) async {
      await tester.pump(Duration(milliseconds: ms));
      await tester.pump(Duration(milliseconds: ms));
    }

    testWidgets('«أكّد إيميلك» تطلع للي ما تأكد، وتختفي بعد ما يضغط الرابط', (tester) async {
      user.verified = false;
      store.clearAll();
      cloud.attach(auth, db);
      await go(tester, cloud.signIn('ali@example.com', 'secret123'));
      await profile(tester);
      expect(find.text('أكّد إيميلك'), findsOneWidget);
      user.clickedLink = true;
      await go(tester, cloud.checkVerified());
      await tester.pump();
      expect(find.text('أكّد إيميلك'), findsNothing);
      await go(tester, cloud.signOut(force: true));
      await wait(tester, 2000);
    }, timeout: _limit);

    testWidgets('الدخول: لوحة المفاتيح ما تتعلّم كلمة المرور، والضغط مرتين يرسل طلب واحد', (tester) async {
      tester.view.physicalSize = const Size(1170, 3200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final refusing = _RefusingAuth();
      cloud.attach(refusing, db);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(false),
        builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const LoginScreen(),
      ));
      await tester.pump();
      final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields.length, 2);
      expect([for (final f in fields) f.autocorrect], [false, false]);
      expect(fields.last.obscureText && !fields.last.enableSuggestions, isTrue);

      await tester.enterText(find.byType(TextField).first, 'ali@example.com');
      await tester.enterText(find.byType(TextField).last, 'secret123');
      await tester.testTextInput.receiveAction(TextInputAction.done); // زر «تم» مرتين
      tester.widget<TextField>(find.byType(TextField).last).onSubmitted!('secret123');
      await wait(tester);
      expect(find.text('الإيميل أو كلمة المرور غير صحيحة'), findsOneWidget);
      expect(refusing.calls, 1);
      await wait(tester, 5000);
    }, timeout: _limit);

    testWidgets('رسائل البنك ما تنقرا وشاشة الدخول مفتوحة: تنتظر صاحبها', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(BankInbox.key, '["شراء\\nمبلغ: SAR 45.50\\nلدى: BINDAWOOD"]');
      store
        ..clearAll()
        ..logout();
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }))));
      await go(tester, checkBankInbox(context));
      expect(store.expenses, isEmpty);
      expect(prefs.getString(BankInbox.key), isNotNull);
      store.loginAsGuest();
      if (context.mounted) await go(tester, checkBankInbox(context));
      expect(store.expenses.single.merchant, 'BINDAWOOD');
      expect(prefs.getString(BankInbox.key), isNull);
      await wait(tester, 5000);
    }, timeout: _limit);

    testWidgets('الشاشة تقول الصدق: الحذف يشمل المصاريف، وملف النسخة يقدر يقراه أي أحد', (tester) async {
      await profile(tester);
      for (final (button, says) in [('حذف كل الفواتير', 'المصاريف'), ('حفظ نسخة احتياطية', 'أي أحد يوصل له يقدر يقراه')]) {
        await tester.tap(find.text(button).first);
        await wait(tester);
        expect(find.textContaining(says), findsWidgets, reason: button);
        await tester.tap(find.text('إلغاء'));
        await wait(tester);
      }
    }, timeout: _limit);

    testWidgets('البيانات التجريبية: الزر لمن بدون حساب بس', (tester) async {
      cloud.attach(auth, db);
      await profile(tester);
      expect(find.text('استرجاع البيانات التجريبية'), findsOneWidget);
      await go(tester, cloud.signIn('ali@example.com', 'secret123'));
      await tester.pump();
      expect(find.text('استرجاع البيانات التجريبية'), findsNothing);
      await go(tester, cloud.signOut(force: true));
      await wait(tester, 2000);
    }, timeout: _limit);

    testWidgets('خروج بدون نت وفيه تعديل: يحذّر، و«إلغاء» ما يمسح شي، و«اطلع» يمسح', (tester) async {
      store.clearAll();
      cloud.attach(auth, db);
      await go(tester, cloud.signIn('ali@example.com', 'secret123'));
      store.add(_p('n1', 'شاشة'));
      await go(tester, cloud.saveNow());
      db.offline = true;
      store.update(_p('n1', 'شاشة 27'));
      await profile(tester);

      await tester.tap(find.text('تسجيل الخروج'));
      await wait(tester);
      await tester.tap(find.text('خروج'));
      await wait(tester);
      expect(find.text('فيه تعديلات ما وصلت لحسابك'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await wait(tester);
      expect(cloud.signedIn, isTrue);
      expect(store.byId('n1')?.name, 'شاشة 27');

      await tester.tap(find.text('تسجيل الخروج'));
      await wait(tester);
      await tester.tap(find.text('خروج'));
      await wait(tester);
      await tester.tap(find.text('اطلع وضيّعها'));
      await wait(tester);
      expect(cloud.signedIn, isFalse);
      expect(store.products, isEmpty);
      expect(store.userName, isEmpty);
      expect(find.text('شاشة الدخول'), findsOneWidget);
      await wait(tester, 6000);
    }, timeout: _limit);

    testWidgets('خروج وكل شي محفوظ: بدون تحذير زيادة', (tester) async {
      store.clearAll();
      cloud.attach(auth, db);
      await go(tester, cloud.signIn('ali@example.com', 'secret123'));
      store.add(_p('n1', 'شاشة'));
      await go(tester, cloud.saveNow());
      await profile(tester);
      await tester.tap(find.text('تسجيل الخروج'));
      await wait(tester);
      await tester.tap(find.text('خروج'));
      await wait(tester);
      expect(find.text('شاشة الدخول'), findsOneWidget);
      expect(store.products, isEmpty);
      await wait(tester, 6000);
    }, timeout: _limit);

    testWidgets('جلسة الحساب انتهت لحالها: الخروج يمسح بياناته من الجوال بعد', (tester) async {
      store
        ..clearAll()
        ..setOwner('u1')
        ..login(email: 'ali@example.com', name: 'علي')
        ..setSynced()
        ..replaceAll([_p('n1', 'شاشة').toJson()], const []);
      cloud.attach(auth, db); // ما فيه جلسة
      await profile(tester);
      await tester.tap(find.text('تسجيل الخروج'));
      await wait(tester);
      await tester.tap(find.text('خروج'));
      await wait(tester);
      expect(store.products, isEmpty);
      expect(store.ownerUid, isNull);
      expect(store.email, isEmpty);
      await wait(tester, 2000);
    }, timeout: _limit);

    testWidgets('النت رجع والتطبيق مفتوح: يعيد المحاولة لحاله', (tester) async {
      store.clearAll();
      cloud.attach(auth, db);
      db.offline = true;
      await go(tester, cloud.signIn('ali@example.com', 'secret123'));
      store.add(_p('n1', 'شاشة'));
      await tester.pump(const Duration(seconds: 2));
      expect(cloud.lastError, isNotNull);
      db.offline = false;
      await tester.pump(const Duration(seconds: 40));
      await tester.pump();
      expect(cloud.statusOf('n1'), SaveResult.synced);
      expect(db.written, contains('users/u1/products/n1'));
      expect(cloud.lastError, isNull);
      await go(tester, cloud.signOut(force: true));
    }, timeout: _limit);

    testWidgets('النت معلّق: الحفظ ما يخلي المستخدم ينتظر أكثر من 15 ثانية', (tester) async {
      store.clearAll();
      cloud.attach(auth, db);
      await go(tester, cloud.signIn('ali@example.com', 'secret123'));
      final gate = Completer<void>();
      db.gate = gate.future;
      unawaited(cloud.pull());
      store.add(_p('n1', 'شاشة'));
      SaveResult? result;
      unawaited(cloud.saveNow().then((r) => result = r));
      await tester.pump(const Duration(seconds: 14));
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(result, SaveResult.pending);
      gate.complete();
      db.gate = null;
      await tester.pump(const Duration(seconds: 1));
      await go(tester, cloud.signOut(force: true));
      await tester.pump(const Duration(seconds: 70));
    }, timeout: _limit);
  });
}
