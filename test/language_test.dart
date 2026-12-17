// اللغة: كل نص ينعرض له عربي وإنجليزي، والبيانات المحفوظة ما تتأثر بتغيير اللغة.
import 'dart:convert';
import 'dart:io';

import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/reminders.dart';
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:damani/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sample_data.dart';
import 'test_fonts.dart';

final _arabic = RegExp(r'[ء-ي]');

/// نصوص عربي في الكود وما تنعرض للمستخدم بالإنجليزي، أو مقصودة.
bool _allowed(String file, String text) {
  // قراءة رسائل البنك والإيميل، وجدول الترجمة نفسه
  if (const ['bank_sms.dart', 'lang.dart', 'email_import.dart', 'text_clean.dart', 'warranty_hint.dart'].any(file.endsWith)) return true;
  if (labelsEn.containsKey(text)) return true; // قيمة محفوظة، وقت العرض تمر على label()
  if (const ['ضيف', 'العربية', 'عربي', 'Firebase غير مربوط'].contains(text)) return true;
  if (file.endsWith('models.dart')) return true; // الأشهر والأيام والأعداد: تحتها اختبار لحالها
  return false;
}

/// كل النصوص اللي في الملف، وما هي داخل `tr(` ولا `_t(` ولا قوائم الدليل العربية.
List<String> _untranslated(String file, String src) {
  final out = <String>[];
  var i = 0;

  // يقرا نص من عند علامة الاقتباس، ويرجّع نهايته
  (String, int) literal(int start) {
    final raw = start > 0 && src[start - 1] == 'r';
    final q = src.startsWith("'''", start) ? "'''" : src[start];
    var j = start + q.length;
    while (j < src.length && !src.startsWith(q, j)) {
      if (!raw && src[j] == r'\') {
        j += 2;
      } else if (!raw && src.startsWith(r'${', j)) {
        var depth = 1;
        j += 2;
        while (depth > 0) {
          if (src[j] == "'" || src[j] == '"') {
            j = literal(j).$2;
            continue;
          }
          if (src[j] == '{') depth++;
          if (src[j] == '}') depth--;
          j++;
        }
      } else {
        j++;
      }
    }
    return (src.substring(start + q.length, j), j + q.length);
  }

  var translated = 0; // عمق الأقواس داخل tr(
  final stack = <bool>[];
  while (i < src.length) {
    final c = src[i];
    if (src.startsWith('//', i)) {
      i = src.indexOf('\n', i);
      if (i < 0) break;
    } else if (c == "'" || c == '"') {
      final (text, end) = literal(i);
      if (translated == 0 && _arabic.hasMatch(text) && !_allowed(file, text)) {
        // نص فيه ${...} وداخله tr(...) عادي، والباقي لازم يكون بدون عربي
        final bare = text.replaceAll(RegExp(r"(?:tr|label)\((?:[^()]|\([^()]*\))*\)"), '');
        if (_arabic.hasMatch(bare)) out.add(text);
      }
      i = end;
    } else if (c == '(') {
      final isTr = RegExp(r'(?:^|[^\w])(?:tr|_t)$').hasMatch(src.substring(i < 4 ? 0 : i - 4, i));
      stack.add(isTr);
      if (isTr) translated++;
      i++;
    } else if (c == ')') {
      if (stack.isNotEmpty && stack.removeLast()) translated--;
      i++;
    } else {
      i++;
    }
  }
  return out;
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });
  tearDown(() => Lang.en = false);

  test('ولا نص عربي في الشاشات والتنبيهات والأخطاء بدون ترجمة', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      var src = f.readAsStringSync();
      // خطوات الدليل العربية (لها نسخة إنجليزية جنبها، واختبارها في bank_sms_test.dart)
      src = src.replaceAll(RegExp(r'static const \w+Steps(?:Ar|En) = <SetupStep>\[.*?\n  \];', dotAll: true), '');
      for (final t in _untranslated(f.path, src)) {
        bad.add('${f.path}: $t');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('كل الفئات والتصنيفات لها اسم إنجليزي', () {
    Lang.en = true;
    for (final c in [...categories, ...ExpenseCategory.all, ...OfficialDoc.kinds]) {
      expect(label(c), isNot(matches(_arabic)), reason: c);
    }
    expect({for (final c in ExpenseCategory.all) label(c)}.length, ExpenseCategory.all.length, reason: 'تصنيفين بنفس الاسم');
  });

  test('التواريخ والأعداد بالإنجليزي: مفرد وجمع', () {
    Lang.en = true;
    expect([daysWord(1), daysWord(2), daysWord(30)], ['1 day', '2 days', '30 days']);
    expect([monthsWord(1), monthsWord(6), monthsWord(12), monthsWord(18), monthsWord(24)], ['1 month', '6 months', '1 year', '18 months', '2 years']);
    expect([daysLeftLabel(1), daysLeftLabel(5), monthsLeftLabel(1), monthsLeftLabel(11)], ['day left', 'days left', 'month left', 'months left']);
    expect([fmtDate(DateTime(2026, 12, 5)), fmtTime(DateTime(2026, 1, 1, 15, 4))], everyElement(isNot(matches(_arabic))));
    expect(monthNames.length + monthNamesShort.length, 24);
    final n = claimStages.length;
    for (final s in [...monthNames, ...monthNamesShort, ...claimStages]) {
      expect(s, isNot(matches(_arabic)));
    }
    Lang.en = false;
    expect(claimStages.length, n);
    expect([daysWord(1), daysWord(2), monthsWord(12)], ['يوم واحد', 'يومان', 'سنة']);
  });

  test('التنبيهات ورسائل الحد بالإنجليزي', () {
    store.setLanguage('en');
    fillExpensesAndDocs();
    final texts = [
      for (final r in Reminders.plan(store.products, docs: store.docs)) ...[r.$2, r.$3],
      for (final n in store.notices) ...[n.title, n.body],
      RateLimited(const Duration(seconds: 20)).message,
      RateLimited(const Duration(minutes: 5)).message,
    ];
    expect(texts.length, greaterThan(6));
    expect(texts.where(_arabic.hasMatch), isEmpty);
  });

  test('تغيير اللغة ما يلمس البيانات المحفوظة، ويبقى بعد إعادة التشغيل', () async {
    store.clearAll();
    store.addExpense(Expense(id: 'e1', merchant: 'بقالة الحي', amount: 12, category: 'بقالة', date: DateTime(2026, 12, 1), source: 'manual'));
    final before = jsonEncode([for (final e in store.expenses) e.toJson()]);
    store.setLanguage('en');
    expect(jsonEncode([for (final e in store.expenses) e.toJson()]), before);
    expect(store.expenses.single.category, 'بقالة'); // قواعد Firestore تقبل الاسم العربي بس

    Lang.en = false;
    await store.load();
    expect((store.language, store.languageChosen), ('en', true));
    store.clearAll();
    expect(store.language, 'en', reason: 'إعداد للجوال نفسه، ما ينمسح مع البيانات');
    store.setLanguage('ar');
    await store.load();
    expect(store.language, 'ar');
  });

  /// كل نص ظاهر في الشاشة (ومعه وصف قارئ الشاشة والتلميحات).
  Set<String> visibleText(WidgetTester tester) => {
        for (final w in tester.widgetList<RichText>(find.byType(RichText))) w.text.toPlainText(),
        for (final w in tester.widgetList<EditableText>(find.byType(EditableText))) w.controller.text,
        for (final w in tester.widgetList<Tooltip>(find.byType(Tooltip))) w.message ?? '',
        for (final w in tester.widgetList<Semantics>(find.byType(Semantics))) w.properties.label ?? '',
        for (final w in tester.widgetList<Image>(find.byType(Image))) w.semanticLabel ?? '',
      };

  testWidgets('كل الشاشات بالإنجليزي: ولا كلمة عربية', (tester) async {
    tester.view.physicalSize = const Size(393, 5000); // طويلة عشان تنبني الصفحة كلها
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.setLanguage('en');
    store.login(email: '', name: 'Sara');
    for (final (i, c) in ExpenseCategory.all.indexed) {
      store.addExpense(Expense(id: 'e$i', merchant: i == 0 ? Expense.unknownMerchant : 'Store $i', amount: 10.0 + i, category: c, date: DateTime.now(), source: 'sms'));
    }
    fillExpensesAndDocs();
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));

    final bad = <String>[];
    void check(String where) {
      for (final t in visibleText(tester)) {
        if (_arabic.hasMatch(t) && t != 'العربية') bad.add('$where: $t');
      }
    }

    for (final route in const [
      Routes.login, Routes.home, Routes.invoices, Routes.stats, Routes.profile, Routes.invoiceForm, Routes.success, Routes.details,
      Routes.claim, Routes.tracking, Routes.notifications, Routes.privacy, Routes.resale, Routes.expenses, Routes.emailImport, Routes.documents, Routes.subscriptions, Routes.monthSummary, Routes.onboarding,
    ]) {
      navigatorKey.currentState!.pushNamedAndRemoveUntil(route, (_) => false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      check(route);
      expect(Directionality.of(tester.element(find.byType(Scaffold).first)), TextDirection.ltr, reason: route);
    }
    // كل المنتجات (لكل حالة ضمان نصوصها)
    for (final p in store.products) {
      navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.details, (_) => false, arguments: p.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      check('details ${p.name}');
    }
    // تعديل مصروف، واختيار الفئة في الفواتير
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.expenses, (_) => false);
    await tester.pumpAndSettle();
    for (final button in ['Unknown', 'Manual', 'Paste bank message']) {
      await tester.tap(find.text(button).first);
      await tester.pumpAndSettle();
      check('expenses: $button');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
    }
    // القوائم اللي تطلع من تحت
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.profile, (_) => false);
    await tester.pumpAndSettle();
    for (final tile in ['Appearance', 'Language']) {
      await tester.tap(find.text(tile).first);
      await tester.pumpAndSettle();
      check(tile);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
    }
    expect(bad, isEmpty, reason: bad.toSet().join('\n'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  // أزرار الفلترة وتاريخ الشراء كانت تنقص بالإنجليزي، ومربع «إضافة» كان نحيف باللغتين
  for (final width in const [360.0, 393.0]) {
    testWidgets('الكلمات الإنجليزية كاملة وما تنقص، بعرض ${width.round()}', (tester) async {
      Limits.resetAll();
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.setLanguage('en');
      addTearDown(() => store.setLanguage('ar'));
      store.login(email: '', name: 'Sara');
      tester.view.physicalSize = Size(width, 1600) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const DamaniApp());
      await tester.pump(const Duration(seconds: 3));
      Future<void> go(String route) async {
        navigatorKey.currentState!.pushNamedAndRemoveUntil(route, (_) => false);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      void whole(Finder text) {
        final p = tester.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)).first);
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
        expect(p.size.width, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity) - 0.5), reason: p.text.toPlainText());
      }

      await go('/invoices');
      for (final label in ['All', 'Active', 'Expiring', 'Expired']) {
        whole(find.descendant(of: find.widgetWithText(SelectChip, label), matching: find.text(label)));
      }
      await go('/invoice-form');
      whole(find.text(fmtDate(today)).first);
      await go('/details');
      final tile = find.ancestor(of: find.text('Add'), matching: find.byType(Container)).first;
      expect(tester.getSize(tile).width, greaterThan(width / 3));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('اختيار اللغة من «حسابي» يبدّل التطبيق كله على طول، ويرجع', (tester) async {
    tester.view.physicalSize = const Size(393, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store.login(email: '', name: 'سارة');
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.profile, (_) => false);
    await tester.pumpAndSettle();

    await tester.tap(find.text('اللغة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('التفضيلات'), findsNothing);
    expect(Directionality.of(tester.element(find.text('Preferences'))), TextDirection.ltr);

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية').last);
    await tester.pumpAndSettle();
    expect(find.text('التفضيلات'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('التفضيلات'))), TextDirection.rtl);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  group('نصوص الآيفون والأندرويد نفسها', () {
    Map<String, dynamic> strings(String path) => (jsonDecode(File(path).readAsStringSync()) as Map)['strings'] as Map<String, dynamic>;

    test('اختصار البنك وأذونات الآيفون باللغتين', () {
      for (final path in ['ios/Runner/Localizable.xcstrings', 'ios/Runner/InfoPlist.xcstrings']) {
        for (final e in strings(path).entries) {
          final loc = (e.value as Map)['localizations'] as Map;
          String value(String l) => ((loc[l] as Map)['stringUnit'] as Map)['value'] as String;
          expect(value('en'), isNot(matches(_arabic)), reason: '$path ${e.key}');
          expect(value('ar'), matches(_arabic), reason: '$path ${e.key}');
        }
      }
      // كل إذن مكتوب في Info.plist له ترجمة
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      for (final m in RegExp(r'<key>(NS\w+UsageDescription)</key>').allMatches(plist)) {
        expect(strings('ios/Runner/InfoPlist.xcstrings').keys, contains(m.group(1)));
      }
    });

    test('اسم التطبيق في أندرويد باللغتين', () {
      expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), contains('android:label="@string/app_name"'));
      expect(File('android/app/src/main/res/values/strings.xml').readAsStringSync(), contains('>ضماني<'));
      expect(File('android/app/src/main/res/values-en/strings.xml').readAsStringSync(), contains('>Damani<'));
    });
  });
}
