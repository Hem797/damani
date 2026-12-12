// حد الطلبات (القاعدة 15)، والنت لو انقطع بنص الطلب، وتأكيد السيرفر قبل «تم».
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:damani/data/cloud.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// سيرفر يرد «كلمة المرور غلط» ويعدّ كم طلب وصله.
class _WrongPassword extends MockFirebaseAuth {
  int calls = 0;
  @override
  Future<UserCredential> signInWithEmailAndPassword({required String email, required String password}) async {
    calls++;
    throw FirebaseAuthException(code: 'wrong-password');
  }
}

Product _p(String id) => Product(id: id, name: 'شاشة', store: 'متجر', category: 'إلكترونيات', price: 500, purchased: today, warrantyMonths: 12, addedAt: today);

void main() {
  group('حد الطلبات', () {
    test('يسمح بالعدد المحدد بس، وبعدها يقول كم ينتظر', () {
      var now = DateTime(2026, 12, 12, 10);
      final l = RateLimiter(max: 3, window: const Duration(minutes: 1), clock: () => now);
      for (var i = 0; i < 3; i++) {
        l.hit();
      }
      expect(() => l.hit(), throwsA(isA<RateLimited>()));
      now = now.add(const Duration(seconds: 30));
      expect(l.wait, const Duration(seconds: 30));
      now = now.add(const Duration(seconds: 30));
      expect(l.wait, isNull);
      l.hit();
    });

    test('رسالة الانتظار مفهومة', () {
      expect(const RateLimited(Duration(seconds: 20)).message, contains('21 ثانية'));
      expect(const RateLimited(Duration(seconds: 70)).message, contains('دقيقتين'));
      expect(authMessage(const RateLimited(Duration(minutes: 4))), contains('5 دقائق'));
    });

    test('الدخول: 5 محاولات غلط، والسادسة ما توصل السيرفر أصلًا', () async {
      Limits.resetAll();
      SharedPreferences.setMockInitialValues({});
      await store.load();
      final auth = _WrongPassword();
      Cloud.instance.attach(auth, FakeFirebaseFirestore());
      for (var i = 0; i < 5; i++) {
        await expectLater(Cloud.instance.signIn('a@b.co', 'x'), throwsA(isA<FirebaseAuthException>()));
      }
      await expectLater(Cloud.instance.signIn('a@b.co', 'x'), throwsA(isA<RateLimited>()));
      expect(auth.calls, 5); // السادسة ما راحت للسيرفر
      Limits.resetAll();
    });

    test('نسيت كلمة المرور: 3 بالساعة', () async {
      Limits.resetAll();
      Cloud.instance.attach(MockFirebaseAuth(), FakeFirebaseFirestore());
      for (var i = 0; i < 3; i++) {
        await Cloud.instance.resetPassword('a@b.co');
      }
      await expectLater(Cloud.instance.resetPassword('a@b.co'), throwsA(isA<RateLimited>()));
      Limits.resetAll();
    });
  });

  group('النت ينقطع بنص الطلب', () {
    test('يعيد المحاولة لو انقطع، وينجح لو رجع', () async {
      var tries = 0;
      final r = await Cloud.instance.retryNetwork(() async {
        if (++tries < 3) throw FirebaseAuthException(code: 'network-request-failed');
        return 'ok';
      });
      expect(r, 'ok');
      expect(tries, 3);
    });

    test('بعد 3 محاولات يقول للمستخدم بوضوح', () async {
      var tries = 0;
      await expectLater(
        Cloud.instance.retryNetwork(() async {
          tries++;
          throw FirebaseAuthException(code: 'network-request-failed');
        }),
        throwsA(isA<FirebaseAuthException>().having((e) => authMessage(e), 'message', contains('النت'))),
      );
      expect(tries, 3);
    });

    test('ما ينتظر للأبد لو السيرفر ما رد', () async {
      await expectLater(
        Cloud.instance.retryNetwork(() => Future<void>.delayed(const Duration(seconds: 5)), tries: 2, timeout: const Duration(milliseconds: 50)),
        throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'network-request-failed')),
      );
    });

    test('الأخطاء الثانية (كلمة مرور غلط) ما تتكرر', () async {
      var tries = 0;
      await expectLater(
        Cloud.instance.retryNetwork(() async {
          tries++;
          throw FirebaseAuthException(code: 'wrong-password');
        }),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(tries, 1);
    });
  });

  group('تأكيد السيرفر قبل «تم»', () {
    late FakeFirebaseFirestore db;

    setUp(() async {
      Limits.resetAll();
      SharedPreferences.setMockInitialValues({});
      await store.load();
      db = FakeFirebaseFirestore();
      Cloud.instance.attach(MockFirebaseAuth(mockUser: MockUser(uid: 'u1', email: 'ali@example.com')), db);
    });

    tearDown(() => Cloud.instance.signOut());

    test('بدون حساب: «محفوظة على جوالك»', () async {
      store.add(_p('g1'));
      expect(await Cloud.instance.saveNow(), SaveResult.local);
      expect(Cloud.instance.statusOf('g1'), SaveResult.local);
    });

    test('بحساب: «تم» بس بعد ما السيرفر يأكّد، ومعها وقت السيرفر', () async {
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      store.add(_p('s1'));
      expect(Cloud.instance.statusOf('s1'), SaveResult.pending);
      expect(await Cloud.instance.saveNow(), SaveResult.synced);
      expect(Cloud.instance.statusOf('s1'), SaveResult.synced);
      expect(Cloud.instance.pending, isFalse);
      final doc = await db.doc('users/u1/products/s1').get();
      expect(doc['updatedAt'], isA<Timestamp>());
    });

    test('تعديل بعد التأكيد يرجع «ينتظر» لين يرتفع', () async {
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      store.add(_p('s2'));
      await Cloud.instance.saveNow();
      store.update(_p('s2').copyWith(name: 'شاشة 27'));
      expect(Cloud.instance.statusOf('s2'), SaveResult.pending);
      expect(await Cloud.instance.saveNow(), SaveResult.synced);
    });

    test('اللي يجي من السحابة فيه updatedAt (وقت السيرفر) وما يخرب الدمج', () async {
      await db.doc('users/u1/products/r1').set({..._p('r1').toJson(), 'updatedAt': FieldValue.serverTimestamp()});
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      expect(store.byId('r1')?.name, 'شاشة');
      expect(Cloud.instance.lastError, isNull);
      expect(Cloud.instance.statusOf('r1'), SaveResult.synced);
    });
  });
}
