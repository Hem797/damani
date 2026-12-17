import 'package:flutter/material.dart';

import '../data/bank_sms.dart';
import '../data/device.dart';
import '../data/premium.dart';
import '../data/store.dart';
import '../data/text_clean.dart';
import '../main.dart' show Routes;
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'main_shell.dart' show EmptyState;
import 'sms_setup_screen.dart';

/// سبب تجاهل رسالة البنك بكلام واضح.
String smsSkipText(SmsSkip s) => switch (s) {
      SmsSkip.notPurchase => tr('هذي الرسالة مو عملية شراء', 'This message isn’t a purchase'),
      SmsSkip.otpOrTransfer => tr('تجاهلناها: رمز تحقق أو حوالة أو عملية مرفوضة', 'Skipped: it’s a verification code, a transfer or a declined transaction'),
      SmsSkip.noAmount => tr('ما لقينا المبلغ في الرسالة', 'We couldn’t find the amount in this message'),
      SmsSkip.foreignCurrency => tr('المبلغ بعملة أجنبية بدون المقابل بالريال — أضفه يدوي', 'The amount is in a foreign currency with no SAR value — add it manually'),
      SmsSkip.tooLong => tr('الرسالة طويلة زيادة', 'This message is too long'),
      SmsSkip.duplicate => tr('هذي العملية مسجلة من قبل', 'This transaction is already logged'),
    };

/// يقرا رسائل البنك اللي وصلت وهو مقفل (من «الاختصارات» أو المشاركة)، ويعلّم المستخدم.
Future<void> checkBankInbox(BuildContext context) async {
  // بدون دخول (شاشة الدخول مفتوحة): الرسايل تنتظر في الجوال، وما تنفتح شاشة المصاريف من الإشعار
  if (!Premium.canUse(Feature.bankSms) || !store.loggedIn) return;
  final (added, _) = await store.processBankInbox();
  if (added == 0 || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(added == 1 ? tr('انسجل مصروف جديد من رسالة البنك', 'Logged a new expense from your bank message') : tr('انسجل $added مصاريف من رسائل البنك', 'Logged $added expenses from your bank messages')),
    action: SnackBarAction(label: tr('عرض', 'View'), onPressed: () => Navigator.of(context).pushNamed(Routes.expenses)),
  ));
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  DateTime _month = DateTime(today.year, today.month);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkBankInbox(context);
    });
  }

  Future<void> _paste() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const PasteSmsSheet(),
    );
    if (text == null || !mounted) return;
    final (e, skip) = store.addFromSms(text);
    if (e == null) {
      Device.toast(context, smsSkipText(skip!), icon: Icons.info_outline_rounded);
      return;
    }
    setState(() => _month = DateTime(e.date.year, e.date.month));
    Device.toast(context, tr('انسجل ${fmt(e.amount, 2)} ر.س — ${e.category}', 'Logged ${fmt(e.amount, 2)} SAR — ${label(e.category)}'), icon: Icons.check_circle_outline_rounded);
  }

  Future<void> _edit([Expense? e]) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (_) => ExpenseSheet(expense: e),
      );

  @override
  Widget build(BuildContext context) {
    if (!Premium.canUse(Feature.bankSms)) {
      return Scaffold(body: SafeArea(child: Column(children: [TopBar(title: tr('المصاريف', 'Expenses')), Expanded(child: Center(child: EmptyState(icon: Icons.lock_outline_rounded, title: tr('هذي الميزة غير متاحة', 'This feature isn’t available'))))])));
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final items = store.expensesIn(_month.year, _month.month).toList()..sort((a, b) => b.date.compareTo(a.date));
            final total = items.fold(0.0, (s, e) => s + e.amount);
            final prev = DateTime(_month.year, _month.month - 1);
            final prevTotal = store.expensesIn(prev.year, prev.month).fold(0.0, (s, e) => s + e.amount);
            final byCat = <String, double>{};
            for (final e in items) {
              byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
            }
            final cats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
            final isCurrent = _month.year == today.year && _month.month == today.month;
            return Column(children: [
              TopBar(
                title: tr('المصاريف', 'Expenses'),
                subtitle: tr('من رسائل البنك', 'From your bank messages'),
                actions: [CircleIconButton(Icons.auto_mode_rounded, label: tr('التسجيل التلقائي', 'Automatic logging'), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SmsSetupScreen())))],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                  children: [
                    Row(children: [
                      IconButton(tooltip: tr('الشهر السابق', 'Previous month'), onPressed: () => setState(() => _month = prev), icon: const Icon(Icons.chevron_left_rounded)),
                      Expanded(child: Text('${monthNames[_month.month - 1]} ${_month.year}', textAlign: TextAlign.center, style: AppText.title)),
                      IconButton(
                        tooltip: tr('الشهر التالي', 'Next month'),
                        onPressed: isCurrent ? null : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ]),
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('مصاريف الشهر', 'Spent this month'), style: AppText.caption),
                        Money(total, size: 28, currencySize: 13),
                        if (prevTotal > 0 && total > 0)
                          Text(
                            total >= prevTotal ? tr('${((total - prevTotal) / prevTotal * 100).round()}% أكثر من ${monthNames[prev.month - 1]}', '${((total - prevTotal) / prevTotal * 100).round()}% more than ${monthNames[prev.month - 1]}') : tr('${((prevTotal - total) / prevTotal * 100).round()}% أقل من ${monthNames[prev.month - 1]}', '${((prevTotal - total) / prevTotal * 100).round()}% less than ${monthNames[prev.month - 1]}'),
                            style: AppText.caption.copyWith(color: total >= prevTotal ? AppColors.warningText : AppColors.successText),
                          ),
                        if (cats.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          for (final c in cats)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(children: [
                                Row(children: [
                                  Icon(ExpenseCategory.icon(c.key), size: 18, color: ExpenseCategory.color(c.key)),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(label(c.key), style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600))),
                                  Text('${(c.value / total * 100).round()}%  ', style: AppText.caption),
                                  Money(c.value, size: 13),
                                ]),
                                const SizedBox(height: 6),
                                ProgressLine(value: c.value / cats.first.value, color: ExpenseCategory.color(c.key), height: 6),
                              ]),
                            ),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: AppButton(tr('الصق رسالة البنك', 'Paste bank message'), icon: Icons.content_paste_rounded, onPressed: _paste)),
                      const SizedBox(width: 8),
                      AppButton(tr('يدوي', 'Manual'), expand: false, kind: ButtonKind.outline, icon: Icons.add_rounded, onPressed: () => _edit()),
                    ]),
                    const SizedBox(height: 12),
                    if (store.expenses.isEmpty)
                      AppCard(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SmsSetupScreen())),
                        child: Row(children: [
                          const ProductTile(icon: Icons.auto_mode_rounded, tone: Tone.gold, size: 40),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(tr('سجّلها تلقائيًا', 'Log them automatically'), style: AppText.title),
                              Text(tr('كل رسالة شراء من البنك تنسجل لحالها — إعداد مرة وحدة', 'Every purchase message from your bank is logged for you — set up once'), style: AppText.caption),
                            ]),
                          ),
                          Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                        ]),
                      ),
                    if (items.isEmpty && store.expenses.isNotEmpty) EmptyState(icon: Icons.receipt_long_outlined, title: tr('ما فيه مصاريف في هالشهر', 'No expenses this month')),
                    for (final (i, e) in items.indexed) ...[
                      if (i == 0 || dateOnly(items[i - 1].date) != dateOnly(e.date))
                        Padding(padding: const EdgeInsets.only(top: 12, bottom: 6), child: Text(relativeDay(e.date), style: AppText.captionMedium.copyWith(color: AppColors.textTertiary))),
                      _tile(e),
                    ],
                  ],
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _tile(Expense e) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          padding: const EdgeInsets.all(12),
          onTap: () => _edit(e),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: ExpenseCategory.color(e.category).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(ExpenseCategory.icon(e.category), color: ExpenseCategory.color(e.category), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.merchantName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                Text('${label(e.category)} · ${fmtTime(e.date)}', style: AppText.caption),
              ]),
            ),
            const SizedBox(width: 8),
            Money(e.amount, size: 14, decimals: e.amount == e.amount.roundToDouble() ? 0 : 2),
          ]),
        ),
      );
}

/// لصق رسالة البنك.
class PasteSmsSheet extends StatefulWidget {
  const PasteSmsSheet({super.key});
  @override
  State<PasteSmsSheet> createState() => _PasteSmsSheetState();
}

class _PasteSmsSheetState extends State<PasteSmsSheet> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('الصق رسالة البنك', 'Paste bank message'), style: AppText.h3),
            Text(tr('انسخ رسالة الشراء من تطبيق الرسائل والصقها هنا. نص الرسالة ما ينحفظ — بس المبلغ والمحل والتاريخ.', 'Copy the purchase message from your messages app and paste it here. The text isn’t saved — only the amount, store and date.'), style: AppText.caption),
            const SizedBox(height: 12),
            TextField(
              controller: _c,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              maxLength: BankSms.maxLength,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: tr('شراء عبر نقاط البيع\nمبلغ: 45.50 SAR\nلدى: ...', 'POS Purchase\nAmount: 45.50 SAR\nAt: ...'), counterText: ''),
              style: AppText.body,
            ),
            const SizedBox(height: 12),
            AppButton(tr('سجّلها', 'Log it'), icon: Icons.check_rounded, onPressed: _c.text.trim().length < 8 ? null : () => Navigator.of(context).pop(_c.text)),
          ]),
        ),
      );
}

/// تعديل أو إضافة مصروف: التصنيف (يتذكره للمحل)، المبلغ، المحل — وحذف، وتحويل لفاتورة ضمان.
class ExpenseSheet extends StatefulWidget {
  const ExpenseSheet({super.key, this.expense});
  final Expense? expense;
  @override
  State<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<ExpenseSheet> {
  late final _amount = TextEditingController(text: widget.expense == null ? '' : fmtPlain(widget.expense!.amount));
  late final _merchant = TextEditingController(text: widget.expense?.merchantName ?? '');
  late String _category = widget.expense?.category ?? 'أخرى';
  bool _tried = false;

  static String fmtPlain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  double? get _value {
    final v = double.tryParse(toLatinDigits(_amount.text).replaceAll(',', '').trim());
    return v == null || v <= 0 || v > Expense.maxAmount ? null : v;
  }

  void _save() {
    setState(() => _tried = true);
    final v = _value;
    final typed = cleanShort(_merchant.text, max: Expense.maxMerchant);
    final m = typed == widget.expense?.merchantName ? widget.expense!.merchant : typed; // ما غيّره: يبقى مثل ما انحفظ
    if (v == null || m.isEmpty) return;
    final e = widget.expense;
    if (e == null) {
      store.addExpense(Expense(id: store.newId(), amount: v, merchant: m, category: _category, date: DateTime.now(), source: 'manual'));
    } else {
      store.updateExpense(e.copyWith(amount: v, merchant: m, category: _category));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e == null ? tr('مصروف جديد', 'New expense') : tr('تعديل المصروف', 'Edit expense'), style: AppText.h3),
            if (e != null) Text('${fmtDate(e.date)} · ${fmtTime(e.date)}${e.source == 'sms' ? tr(' · من رسالة البنك', ' · from a bank message') : ''}', style: AppText.caption),
            const SizedBox(height: 12),
            TextField(
              controller: _merchant,
              maxLength: Expense.maxMerchant,
              inputFormatters: const [LatinDigitsFormatter()],
              decoration: InputDecoration(labelText: tr('المحل', 'Store'), counterText: '', errorText: _tried && cleanText(_merchant.text).isEmpty ? tr('اكتب اسم المحل', 'Enter the store name') : null),
              style: AppText.bodyMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [DecimalDigitsFormatter()],
              maxLength: 10,
              decoration: InputDecoration(labelText: tr('المبلغ', 'Amount'), suffixText: tr('ر.س', 'SAR'), counterText: '', errorText: _tried && _value == null ? tr('اكتب مبلغ صحيح', 'Enter a valid amount') : null),
              style: AppText.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(tr('التصنيف', 'Category'), style: AppText.title),
            if (e != null) Text(tr('نتذكره لـ «${e.merchantName}» المرة الجاية', 'We’ll remember it for “${e.merchantName}” next time'), style: AppText.caption),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final c in ExpenseCategory.all) SelectChip(label(c), icon: ExpenseCategory.icon(c), selected: _category == c, onTap: () => setState(() => _category = c)),
            ]),
            const SizedBox(height: 16),
            AppButton(tr('حفظ', 'Save'), icon: Icons.check_rounded, onPressed: _save),
            if (e != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: AppButton(tr('حوّلها لفاتورة ضمان', 'Turn into a warranty invoice'), kind: ButtonKind.outline, icon: Icons.verified_outlined, height: 46, onPressed: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.pushNamed(Routes.invoiceForm, arguments: InvoiceDraft(store: e.merchant == Expense.unknownMerchant ? null : e.merchant, total: e.amount, date: e.date));
                  }),
                ),
                const SizedBox(width: 8),
                AppButton(tr('حذف', 'Delete'), expand: false, kind: ButtonKind.outline, icon: Icons.delete_outline_rounded, height: 46, onPressed: () {
                  store.removeExpense(e.id);
                  Navigator.of(context).pop();
                }),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}
