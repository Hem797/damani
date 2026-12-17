// سهولة الوصول (شروط أبل وGoogle): كل زر له اسم يقراه قارئ الشاشة، ومكان ضغطه 44 على الأقل، ونصه واضح على خلفيته.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:damani/screens/documents_screen.dart';
import 'package:damani/screens/expenses_screen.dart';
import 'package:damani/screens/sms_setup_screen.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:damani/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sample_data.dart';
import 'test_fonts.dart';

const _routes = [
  Routes.onboarding, Routes.login, Routes.home, Routes.invoices, Routes.stats, Routes.profile, Routes.invoiceForm, Routes.success, Routes.details,
  Routes.claim, Routes.tracking, Routes.notifications, Routes.privacy, Routes.resale, Routes.expenses, Routes.emailImport, Routes.documents, Routes.subscriptions, Routes.monthSummary,
];

String _hex(Color c) => c.toARGB32().toRadixString(16).substring(2);

/// تباين كل نص ظاهر: لون النص من الـ style نفسه، ولون الخلفية أكثر لون تحته.
/// ما نستخدم textContrastGuideline لأنه يخمّن لون النص من البكسلات، ورسم الخط يختلف بين ماك ولينكس فتختلف النتيجة.
Future<Set<String>> _contrast(WidgetTester tester, String screen) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final size = view.size;
  late final ByteData data;
  late final int width, height;
  final ratio = 1 / tester.view.devicePixelRatio;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & (size * tester.view.devicePixelRatio), pixelRatio: ratio);
    width = image.width;
    height = image.height;
    data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
  });
  double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  final out = <String>{};
  for (final e in find.byType(RichText).hitTestable().evaluate()) {
    final text = (e.widget as RichText).text;
    final words = text.toPlainText(includePlaceholders: false).trim();
    if (words.isEmpty || (text is TextSpan && text.style?.fontFamily == 'MaterialIcons')) continue;
    // زر مقفل (ما ينضغط الحين): معفي من شرط التباين في WCAG
    final button = e.findAncestorWidgetOfExactType<AppButton>();
    if (button != null && button.onPressed == null) continue;
    final box = e.renderObject! as RenderBox;
    final rect = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size).intersect(Offset.zero & size);
    // الخلفية: أكثر لون تحت النص غير لون النص نفسه (فوق التدرّج كل بكسل لونه غير، فنجمع الألوان القريبة)
    final ink = text is TextSpan ? (text.style?.color ?? (text.children?.firstOrNull as TextSpan?)?.style?.color) : null;
    bool near(int r, int g, int b) => ink != null && ink.a > 0.95 && ((ink.r * 255 - r).abs() + (ink.g * 255 - g).abs() + (ink.b * 255 - b).abs()) < 60;
    final groups = <int, List<int>>{};
    for (var y = math.max(0, rect.top.floor()); y < math.min(height, rect.bottom.ceil()); y++) {
      for (var x = math.max(0, rect.left.floor()); x < math.min(width, rect.right.ceil()); x++) {
        final o = (y * width + x) * 4;
        final r = data.getUint8(o), g = data.getUint8(o + 1), b = data.getUint8(o + 2);
        if (near(r, g, b)) continue;
        final sum = groups.putIfAbsent((r >> 4) << 8 | (g >> 4) << 4 | b >> 4, () => [0, 0, 0, 0]);
        sum[0] += r;
        sum[1] += g;
        sum[2] += b;
        sum[3]++;
      }
    }
    if (groups.isEmpty) {
      out.add('وضوح | $screen | $words | النص بنفس لون الخلفية');
      continue;
    }
    final top = groups.values.reduce((a, b) => a[3] >= b[3] ? a : b);
    final bg = Color.fromARGB(255, top[0] ~/ top[3], top[1] ~/ top[3], top[2] ~/ top[3]);
    text.visitChildren((span) {
      final style = span.style ?? text.style;
      if (span is! TextSpan || (span.text ?? '').trim().isEmpty || style?.color == null) return true;
      final fontSize = style!.fontSize ?? 14;
      final bold = (style.fontWeight ?? FontWeight.w400).value >= 700;
      final need = fontSize >= 18 || (bold && fontSize >= 14) ? 3.0 : 4.5;
      final got = contrast(Color.alphaBlend(style.color!, bg), bg);
      if (got < need - 0.01) out.add('وضوح | $screen | $words | ${got.toStringAsFixed(2)} < $need (خط $fontSize، ${_hex(Color.alphaBlend(style.color!, bg))} على ${_hex(bg)})');
      return true;
    });
  }
  return out;
}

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
      fillExpensesAndDocs();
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
        problems.addAll(await _contrast(tester, name));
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
      for (final sheet in [const BudgetSheet(), const DocumentSheet()]) {
        unawaited(showModalBottomSheet<void>(context: navigatorKey.currentContext!, isScrollControlled: true, backgroundColor: AppColors.surface, builder: (_) => sheet));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1200));
        await check('${sheet.runtimeType}');
        navigatorKey.currentState!.pop();
        await tester.pump(const Duration(milliseconds: 800));
      }
      semantics.dispose();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
