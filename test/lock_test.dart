// قفل التطبيق: الشاشات تحت القفل ما يوصل لها قارئ الشاشة ولا اللمس ولا لوحة المفاتيح،
// والغطاء يطلع أول ما يطلع التطبيق من الواجهة.
import 'package:damani/data/lock.dart';
import 'package:damani/data/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'biometric': true});
    await store.load();
    // نافذة البصمة ما تشتغل في الاختبار: نخليها ترجع «رفض»
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/local_auth'),
      (call) async => false,
    );
  });

  Widget app(VoidCallback onTap) => MaterialApp(
        home: LockGate(
          child: Scaffold(body: Center(child: ElevatedButton(onPressed: onTap, child: const Text('فاتورة سرية')))),
        ),
      );

  testWidgets('مقفل: قارئ الشاشة ما يشوف الفواتير، والضغط ولوحة المفاتيح ما يوصلون', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(app(() => taps++));
    await tester.pump();

    expect(find.semantics.byLabel('فاتورة سرية'), findsNothing);
    expect(find.text('ضماني مقفل'), findsOneWidget);

    // لمس مباشر على مكان الزر
    await tester.tap(find.text('فاتورة سرية'), warnIfMissed: false);
    // لوحة مفاتيح: Tab ثم Enter
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 0);
    semantics.dispose();
  });

  testWidgets('بدون قفل: كل شي طبيعي', (tester) async {
    store.setBiometric(false);
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(app(() => taps++));
    await tester.pump();
    expect(find.semantics.byLabel('فاتورة سرية'), findsOneWidget);
    await tester.tap(find.text('فاتورة سرية'));
    expect(taps, 1);
    semantics.dispose();
  });

  test('متى نقفل؟ بعد دقيقة، أو لو ساعة الجوال انلعب فيها', () {
    const s = Duration(seconds: 1);
    expect(LockGate.shouldLock(s * 30, s * 30), isFalse);
    expect(LockGate.shouldLock(s * 61, s * 61), isTrue);
    expect(LockGate.shouldLock(s * 61, s * 5), isTrue, reason: 'الجوال نام: العدّاد يوقف والساعة تمشي');
    expect(LockGate.shouldLock(s * -3600, s * 5), isTrue, reason: 'رجّع الساعة لورا');
    expect(LockGate.shouldLock(s * 3, s * 50), isTrue, reason: 'رجّع الساعة شوي');
    expect(LockGate.shouldLock(s * 3, s * 600), isTrue);
  });

  testWidgets('أحد رجّع ساعة الجوال عشان يتخطى القفل: ينقفل', (tester) async {
    var now = DateTime(2026, 12, 15, 10);
    LockGate.clock = () => now;
    addTearDown(() => LockGate.clock = DateTime.now);
    await tester.pumpWidget(app(() {}));
    await tester.pump();
    Future<bool> lockedAfter(Duration away) async {
      (tester.state(find.byType(LockGate)) as dynamic).unlockForTest();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      now = now.add(away);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      return find.text('ضماني مقفل').evaluate().isNotEmpty;
    }

    expect(await lockedAfter(const Duration(seconds: 20)), isFalse);
    expect(await lockedAfter(const Duration(minutes: 5)), isTrue);
    expect(await lockedAfter(const Duration(hours: -3)), isTrue);
  });

  testWidgets('الغطاء يطلع لما التطبيق يطلع من الواجهة (قائمة التطبيقات المفتوحة)', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(() {}));
    await tester.pump();
    (tester.state(find.byType(LockGate)) as dynamic).unlockForTest();
    await tester.pump();
    expect(find.text('ضماني مقفل'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await tester.pump();
    expect(find.text('ضماني مقفل'), findsOneWidget);
    expect(find.semantics.byLabel('فاتورة سرية'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('ضماني مقفل'), findsNothing);
    expect(find.semantics.byLabel('فاتورة سرية'), findsOneWidget);
    semantics.dispose();
  });
}
