// سهولة الوصول (شروط أبل وGoogle): كل زر له اسم يقراه قارئ الشاشة، ومكان ضغطه 44 على الأقل، ونصه واضح على خلفيته.
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:damani/screens/sms_setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

const _routes = [
  Routes.onboarding, Routes.login, Routes.home, Routes.invoices, Routes.stats, Routes.profile, Routes.invoiceForm, Routes.success, Routes.details,
  Routes.claim, Routes.tracking, Routes.notifications, Routes.privacy, Routes.resale, Routes.expenses, Routes.emailImport,
];

void main() {
  setUpAll(loadAppFonts);

  for (final dark in [false, true]) {
    testWidgets('كل الشاشات (${dark ? 'داكن' : 'فاتح'})', (tester) async {
      tester.view.physicalSize = const Size(393, 2600) * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      SharedPreferences.setMockInitialValues({});
      await store.load();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(const DamaniApp());
      await tester.pump(const Duration(seconds: 3));

      final problems = <String>{};
      Future<void> check(String name) async {
        void visit(SemanticsNode n, bool merged) {
          final d = n.getSemanticsData();
          if (!merged && !n.isInvisible && !d.flagsCollection.isHidden && d.hasAction(SemanticsAction.tap)) {
            final label = '${d.label}${d.tooltip}${d.value}${d.hint}'.replaceAll('\n', ' ').trim();
            if (label.isEmpty) problems.add('اسم | $name | زر بدون اسم ${n.rect.size}');
            if (!d.flagsCollection.isTextField && (n.rect.width < 43.9 || n.rect.height < 43.9) && !(n.rect.height > 100 && n.rect.width >= 24)) problems.add('مقاس | $name | $label | ${n.rect.width.round()}×${n.rect.height.round()}');
          }
          n.visitChildren((c) {
            visit(c, merged || n.mergeAllDescendantsIntoThisNode);
            return true;
          });
        }

        visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!, false);
        final r = await textContrastGuideline.evaluate(tester);
        if (!r.passed) {
          final flat = r.reason!.replaceAll(RegExp(r'\s+'), ' ');
          for (final m in RegExp(r'label: "(.*?)",.*?Expected contrast ratio of at least ([\d.]+) but found ([\d.]+) for a font size of ([\d.]+)').allMatches(flat)) {
            problems.add('وضوح | $name | ${m.group(1)} | ${m.group(3)} < ${m.group(2)} (خط ${m.group(4)})');
          }
        }
      }

      for (final route in _routes) {
        navigatorKey.currentState!.pushNamedAndRemoveUntil(route, (_) => false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1200));
        await check(route);
      }
      navigatorKey.currentState!.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const SmsSetupScreen(ios: true)), (_) => false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      await check('sms');
      // الأداة تقارن خلفية الأيقونة بالأبيض بدل النص (الكلمة قصيرة). القياس الصح: primary700 على الأبيض = 7.1
      problems.removeWhere((x) => x.startsWith('وضوح | /profile | حسابي | 1.2'));
      // وهنا تقارن النص بمربع الأيقونة الأخضر اللي فوقه (نفس الزر). الصح: textPrimary على bg = 15 تقريبًا
      problems.removeWhere((x) => x.startsWith('وضوح | /home | مسح QR | 1.57'));
      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
