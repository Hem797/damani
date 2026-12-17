import 'package:flutter/material.dart';

import '../data/bank_sms.dart';
import '../data/device.dart';
import '../data/premium.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../data/subscriptions.dart';
import '../data/text_clean.dart';
import '../main.dart' show Routes;
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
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

/// فاتورة معبّاة من مصروف: المحل والمبلغ والتاريخ، والباقي يكمله المستخدم.
InvoiceDraft draftFrom(Expense e) => InvoiceDraft(store: e.merchant == Expense.unknownMerchant ? null : e.merchant, total: e.amount, date: e.date, expenseId: e.id);

String _boughtFrom(Expense e) => tr('شريت من ${e.merchantName} بـ${fmt(e.amount)} ر.س', 'You spent ${fmt(e.amount)} SAR at ${e.merchantName}');

/// انسجل شراء من محل أجهزة: نسأله عن ضمانه على طول.
void _offerWarranty(BuildContext context, Expense e) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${_boughtFrom(e)}. ${tr('تبي تحفظ ضمانها؟', 'Save the warranty?')}'),
      action: SnackBarAction(label: tr('احفظ ضمانها', 'Save warranty'), onPressed: () => Navigator.of(context).pushNamed(Routes.invoiceForm, arguments: draftFrom(e))),
    ));

/// «تبي تحفظ ضمانها؟» في الرئيسية والمصاريف، لين يحفظها أو يقول لا.
class WarrantyHintCard extends StatelessWidget {
  const WarrantyHintCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final e = store.warrantyHint;
    if (e == null) return const SizedBox.shrink();
    return CalloutCard(
      icon: Icons.verified_user_outlined,
      tone: Tone.primary,
      title: tr('تبي تحفظ ضمانها؟', 'Save the warranty?'),
      sub: '${_boughtFrom(e)}. ${tr('صوّر الفاتورة الحين قبل ما تضيع.', 'Snap the invoice now before it gets lost.')}',
      action: tr('احفظ ضمانها', 'Save warranty'),
      onAction: () => Navigator.of(context).pushNamed(Routes.invoiceForm, arguments: draftFrom(e)),
      dismiss: tr('لا شكرًا', 'No thanks'),
      onDismiss: () => store.dismissHint(e.id),
    );
  }
}

/// يقرا رسائل البنك اللي وصلت وهو مقفل (من «الاختصارات» أو المشاركة)، ويعلّم المستخدم.
Future<void> checkBankInbox(BuildContext context) async {
  // بدون دخول (شاشة الدخول مفتوحة): الرسايل تنتظر في الجوال، وما تنفتح شاشة المصاريف من الإشعار
  if (!Premium.canUse(Feature.bankSms) || !store.loggedIn) return;
  final before = store.warrantyHint?.id;
  final (added, _) = await store.processBankInbox();
  if (added == 0 || !context.mounted) return;
  if (store.warrantyHint case final e? when e.id != before) return _offerWarranty(context, e);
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
    final text = await showSheet<String>(context, (_) => const PasteSmsSheet(), tall: true);
    if (text == null || !mounted) return;
    final (e, skip) = store.addFromSms(text);
    if (e == null) {
      Device.toast(context, smsSkipText(skip!), icon: Icons.info_outline_rounded);
      return;
    }
    setState(() => _month = DateTime(e.date.year, e.date.month));
    if (store.warrantyHint?.id == e.id) return _offerWarranty(context, e);
    Device.toast(context, tr('انسجل ${fmt(e.amount, 2)} ر.س — ${e.category}', 'Logged ${fmt(e.amount, 2)} SAR — ${label(e.category)}'), icon: Icons.check_circle_outline_rounded);
  }

  Future<void> _edit([Expense? e]) => showSheet<void>(context, (_) => ExpenseSheet(expense: e), tall: true);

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
            final subs = Premium.canUse(Feature.subscriptions) ? store.subscriptions : const <Subscription>[];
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
                    const WarrantyHintCard(),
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
                        if (isCurrent) _budget(),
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
                    if (isCurrent && subs.isNotEmpty) ...[
                      _link(Icons.autorenew_rounded, tr('تدفع ${fmt(Subscriptions.total(subs))} ر.س بالشهر', 'You pay ${fmt(Subscriptions.total(subs))} SAR a month'), tr('على ${Subscriptions.countWord(subs.length)}', 'on ${Subscriptions.countWord(subs.length)}'), Routes.subscriptions),
                      const SizedBox(height: 12),
                    ],
                    if (items.isNotEmpty && Premium.canUse(Feature.monthSummary)) ...[
                      _link(Icons.ios_share_rounded, tr('ملخص ${monthNames[_month.month - 1]}', '${monthNames[_month.month - 1]} in review'), tr('بطاقة تشاركها، وتقدر تخفي المبالغ', 'A card to share, with amounts hidden if you like'), Routes.monthSummary),
                      const SizedBox(height: 12),
                    ],
                    Row(children: [
                      Expanded(child: AppButton(tr('الصق رسالة البنك', 'Paste bank message'), icon: Icons.content_paste_rounded, onPressed: _paste)),
                      const SizedBox(width: 8),
                      AppButton(tr('يدوي', 'Manual'), expand: false, kind: ButtonKind.outline, icon: Icons.add_rounded, onPressed: _edit),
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

  Widget _link(IconData icon, String title, String sub, String route) => AppCard(
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).pushNamed(route, arguments: _month),
        child: Row(children: [
          ProductTile(icon: icon, tone: Tone.indigo, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.title),
              Text(sub, style: AppText.caption),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
        ]),
      );

  Future<void> _editBudget() => showSheet<void>(context, (_) => const BudgetSheet(), tall: true);

  /// كم باقي من ميزانية الشهر، أو زر تحديدها.
  Widget _budget() {
    final used = store.budgetUsed;
    if (used == null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: _editBudget,
          style: TextButton.styleFrom(minimumSize: const Size(48, 44), padding: EdgeInsets.zero),
          icon: const Icon(Icons.savings_outlined, size: 20),
          label: Text(tr('حدد ميزانية الشهر', 'Set a monthly budget')),
        ),
      );
    }
    final left = store.budget! - store.monthSpent;
    final (bar, text) = switch (store.budgetLevel) {
      100 => (AppColors.danger500, AppColors.dangerText),
      80 => (AppColors.warning500, AppColors.warningText),
      _ => (AppColors.success500, AppColors.textSecondary),
    };
    return InkWell(
      onTap: _editBudget,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ProgressLine(value: used.clamp(0, 1), color: bar, height: 8),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(
                left >= 0 ? tr('باقي ${fmt(left)} من ميزانية ${fmt(store.budget!)} ر.س', '${fmt(left)} left of your ${fmt(store.budget!)} SAR budget') : tr('تعدّيت ميزانية ${fmt(store.budget!)} ر.س بـ${fmt(-left)}', '${fmt(-left)} over your ${fmt(store.budget!)} SAR budget'),
                style: AppText.captionMedium.copyWith(color: text),
              ),
            ),
            Icon(Icons.edit_outlined, size: 18, color: AppColors.textTertiary, semanticLabel: tr('تعديل', 'Edit')),
          ]),
        ]),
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

/// تحديد ميزانية الشهر أو تعديلها أو شيلها.
class BudgetSheet extends StatefulWidget {
  const BudgetSheet({super.key});
  @override
  State<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<BudgetSheet> {
  late final _amount = TextEditingController(text: store.budget == null ? '' : plainAmount(store.budget!));
  bool _tried = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final v = parseAmount(_amount.text);
    if (v == null) return setState(() => _tried = true);
    store.setBudget(v);
    Reminders.requestPermission(); // بدونه ما يوصله تنبيه 80%
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('ميزانية الشهر', 'Monthly budget'), style: AppText.h3),
            Text(tr('كم تبي تصرف بالشهر على مصاريفك اليومية؟ ننبهك لما توصل 80% ولما تخلص.', 'How much do you want to spend a month on daily expenses? We’ll alert you at 80% and when it runs out.'), style: AppText.caption),
            const SizedBox(height: 12),
            AmountField(_amount, label: tr('المبلغ', 'Amount'), error: _tried && parseAmount(_amount.text) == null, autofocus: true),
            const SizedBox(height: 12),
            AppButton(tr('حفظ', 'Save'), icon: Icons.check_rounded, onPressed: _save),
            if (store.budget != null) ...[
              const SizedBox(height: 8),
              AppButton(tr('شيل الميزانية', 'Remove budget'), kind: ButtonKind.ghost, height: 46, onPressed: () {
                store.setBudget(null);
                Navigator.of(context).pop();
              }),
            ],
          ]),
        ),
      );
}

/// مبلغ مكتوب بأي أرقام (عربي أو إنجليزي)، أو null لو غلط.
double? parseAmount(String text) {
  final v = double.tryParse(toLatinDigits(text).replaceAll(',', '').trim());
  return v == null || v <= 0 || v > Expense.maxAmount ? null : v;
}

/// المبلغ بدون فواصل، لخانة الكتابة.
String plainAmount(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);

class AmountField extends StatelessWidget {
  const AmountField(this.controller, {super.key, required this.label, required this.error, this.autofocus = false});
  final TextEditingController controller;
  final String label;
  final bool error, autofocus;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [DecimalDigitsFormatter()],
        maxLength: 10,
        decoration: InputDecoration(labelText: label, suffixText: tr('ر.س', 'SAR'), counterText: '', errorText: error ? tr('اكتب مبلغ صحيح', 'Enter a valid amount') : null),
        style: AppText.bodyMedium,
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
  late final _amount = TextEditingController(text: widget.expense == null ? '' : plainAmount(widget.expense!.amount));
  late final _merchant = TextEditingController(text: widget.expense?.merchantName ?? '');
  late String _category = widget.expense?.category ?? 'أخرى';
  bool _tried = false;

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  double? get _value => parseAmount(_amount.text);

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
            AmountField(_amount, label: tr('المبلغ', 'Amount'), error: _tried && _value == null),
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
                    nav.pushNamed(Routes.invoiceForm, arguments: draftFrom(e));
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
