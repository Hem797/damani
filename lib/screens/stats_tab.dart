import 'package:flutter/material.dart';

import '../data/device.dart';
import '../data/premium.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class StatsTab extends StatefulWidget {
  const StatsTab({super.key});
  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  bool _yearly = true;

  /// كم سطر نعرض قبل «عرض الكل» في الفئات والمتاجر.
  static const _rowsShown = 5;
  bool _allCats = false, _allStores = false;
  int _year = today.year;
  int _month = today.month;

  String _compare(double now, double before, String label) {
    if (before <= 0) return '';
    final d = ((now - before) / before * 100).round();
    if (d.abs() > 400) return '';
    return '${d.abs()}% ${d >= 0 ? tr('أكثر من', 'more than') : tr('أقل من', 'less than')} $label';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final months = store.monthly(_year);
          final shown = _year == today.year ? today.month : 12;
          final maxV = months.take(shown).fold(1.0, (m, v) => v > m ? v : m);
          const chartH = 118.0;
          final items = _yearly ? store.inYear(_year).toList() : store.inMonth(_year, _month).toList();
          final total = items.fold(0.0, (s, p) => s + p.price);
          final vat = items.fold(0.0, (s, p) => s + p.vatAmount);
          final prevMonth = DateTime(_year, _month - 1);
          final compare = _yearly
              ? _compare(total, store.totalYear(_year - 1), '${_year - 1}')
              : _compare(total, store.totalMonth(prevMonth.year, prevMonth.month), monthNames[prevMonth.month - 1]);
          final up = compare.contains(tr('أكثر', 'more'));
          final cats = store.categoryShare(items);
          // التفاصيل (الفئات والمتاجر بالمبالغ والمتوسطات) ميزة مدفوعة لاحقًا — حاليًا كل شي مجاني
          final full = Premium.canUse(Feature.spendingReport);
          final catRows = full ? store.byCategory(items) : const <SpendRow>[];
          final storeRows = full ? store.byStore(items) : const <SpendRow>[];
          final period = _yearly ? '$_year' : '${monthNames[_month - 1]} $_year';
          return SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('الإحصائيات', 'Stats'), style: AppText.h1),
                      Text(tr('ملخص مشترياتك وضماناتك', 'Your purchases and warranties at a glance'), style: AppText.caption),
                    ]),
                  ),
                  PopupMenuButton<int>(
                    tooltip: tr('السنة', 'Year'),
                    onSelected: (y) => setState(() {
                      _year = y;
                      _month = y == today.year ? today.month : 12;
                    }),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    itemBuilder: (_) => [for (final y in store.years) PopupMenuItem(value: y, child: Text('$y', style: AppText.bodyMedium))],
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.border)),
                      child: Row(children: [Text('$_year', style: AppText.title.copyWith(fontSize: 13)), Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textSecondary)]),
                    ),
                  ),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 130),
                  children: [
                    if (Premium.canUse(Feature.bankSms)) ...[
                      const ExpensesEntryCard(),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      height: 50,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
                      child: Row(children: [
                        for (final (i, l) in [(0, tr('شهري', 'Monthly')), (1, tr('سنوي', 'Yearly'))])
                          Expanded(
                            child: Semantics(
                              container: true,
                              button: true,
                              selected: (i == 1) == _yearly,
                              child: GestureDetector(
                              onTap: () => setState(() => _yearly = i == 1),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: (i == 1) == _yearly ? AppColors.primaryFill : Colors.transparent, borderRadius: BorderRadius.circular(11)),
                                child: Text(l, style: AppText.captionMedium.copyWith(fontSize: 13, fontWeight: (i == 1) == _yearly ? FontWeight.w700 : FontWeight.w500, color: (i == 1) == _yearly ? Colors.white : AppColors.textSecondary)),
                              ),
                            )),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      child: Column(children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_yearly ? tr('إجمالي المشتريات في $_year', 'Total purchases in $_year') : tr('مشتريات $period', 'Purchases in $period'), style: AppText.caption),
                              Money(total, size: 28, currencySize: 13),
                            ]),
                          ),
                          if (compare.isNotEmpty)
                            Container(
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(color: up ? AppColors.warning50 : AppColors.success50, borderRadius: BorderRadius.circular(14)),
                              child: Row(children: [
                                Icon(up ? Icons.trending_up_rounded : Icons.trending_down_rounded, size: 16, color: up ? AppColors.warning500 : AppColors.success500),
                                const SizedBox(width: 2),
                                Text(compare, style: AppText.label.copyWith(fontSize: 10, fontWeight: FontWeight.w700, color: up ? AppColors.warningText : AppColors.success500)),
                              ]),
                            ),
                        ]),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: chartH + 22,
                          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            for (var i = 0; i < shown; i++)
                              Expanded(
                                child: Semantics(
                                  container: true,
                                  button: true,
                                  selected: !_yearly && i == _month - 1,
                                  label: '${monthNames[i]}${tr('،', ',')} ${tr('${fmt(months[i])} ر.س', '${fmt(months[i])} SAR')}',
                                  excludeSemantics: true,
                                  onTap: () => setState(() {
                                    _month = i + 1;
                                    _yearly = false;
                                  }),
                                  child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() {
                                    _month = i + 1;
                                    _yearly = false;
                                  }),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                                    TweenAnimationBuilder<double>(
                                      tween: Tween(begin: 0, end: months[i] / maxV * chartH),
                                      duration: Duration(milliseconds: 500 + i * 40),
                                      curve: Curves.easeOutCubic,
                                      builder: (_, h, __) {
                                        final sel = _yearly ? i == shown - 1 : i == _month - 1;
                                        return Container(
                                          width: 16,
                                          height: h < 8 ? 8 : h,
                                          decoration: BoxDecoration(
                                            gradient: sel ? AppColors.buttonGradient : null,
                                            color: sel ? null : AppColors.primary100,
                                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      monthNamesShort[i],
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.visible,
                                      style: AppText.label.copyWith(
                                        fontSize: 9,
                                        height: 12 / 9,
                                        fontWeight: (!_yearly && i == _month - 1) ? FontWeight.w700 : FontWeight.w500,
                                        color: (!_yearly && i == _month - 1) || (_yearly && i == shown - 1) ? AppColors.primary700 : AppColors.textTertiary,
                                      ),
                                    ),
                                  ]),
                                )),
                              ),
                          ]),
                        ),
                        const SizedBox(height: 4),
                        Text(tr('اضغط على أي شهر لعرض تفاصيله', 'Tap any month to see its details'), style: AppText.caption.copyWith(fontSize: 11, color: AppColors.textTertiary)),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(child: _kpi(Icons.account_balance_outlined, tr('الضريبة المدفوعة', 'VAT paid'), Money(vat, size: 16, color: AppColors.goldText), AppColors.gold100, AppColors.gold700)),
                          const SizedBox(width: 8),
                          Expanded(child: _kpi(Icons.receipt_long_outlined, tr('عدد الفواتير', 'Invoices'), Text(items.length == 1 ? tr('فاتورة واحدة', '1 invoice') : tr('${items.length} فاتورة', nEn(items.length, 'invoice')), style: AppText.title.copyWith(fontSize: 16, color: AppColors.primary800)), AppColors.primary50, AppColors.primary700)),
                        ]),
                        if (full && _yearly && total > 0) ...[
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(child: _kpi(Icons.calendar_month_outlined, tr('متوسط الشهر', 'Monthly average'), Money(store.monthlyAverage(_year), size: 16, color: AppColors.primary800), AppColors.primary50, AppColors.primary700)),
                            const SizedBox(width: 8),
                            Expanded(child: _kpi(Icons.shopping_bag_outlined, tr('متوسط الفاتورة', 'Average invoice'), Money(total / items.length, size: 16, color: AppColors.primary800), AppColors.primary50, AppColors.primary700)),
                          ]),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      child: Column(children: [
                        Row(children: [Text(tr('حسب الفئة', 'By category'), style: AppText.title), const Spacer(), Text(period, style: AppText.caption.copyWith(color: AppColors.textTertiary))]),
                        const SizedBox(height: 12),
                        if (cats.isEmpty)
                          EmptyState(icon: Icons.donut_large_rounded, title: tr('ما فيه مشتريات في هذي الفترة', 'No purchases in this period'))
                        else
                          Row(children: [
                            SizedBox(
                              width: 128,
                              height: 128,
                              child: Stack(alignment: Alignment.center, children: [
                                Positioned.fill(child: CustomPaint(painter: DonutPainter([for (final c in cats) (c.$2, c.$3)]))),
                                Column(mainAxisSize: MainAxisSize.min, children: [
                                  Text(cats.length == 1 ? tr('فئة واحدة', '1 category') : tr('${cats.length} فئات', '${cats.length} categories'), style: AppText.label.copyWith(fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
                                  Text('${(cats.first.$2 * 100).round()}%', style: AppText.h2.copyWith(fontSize: 22, height: 1.25)),
                                  Text(label(cats.first.$1), style: AppText.label.copyWith(fontSize: 10, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
                                ]),
                              ]),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(children: [
                                for (final c in cats)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 5),
                                    child: Row(children: [
                                      Container(width: 10, height: 10, decoration: BoxDecoration(color: c.$3, borderRadius: BorderRadius.circular(3))),
                                      const SizedBox(width: 8),
                                      Expanded(child: Text(label(c.$1), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.captionMedium.copyWith(color: AppColors.textPrimary))),
                                      Text('${(c.$2 * 100).round()}%', style: AppText.label.copyWith(fontSize: 12, fontWeight: FontWeight.w700)),
                                    ]),
                                  ),
                              ]),
                            ),
                          ]),
                        if (catRows.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          const Divider(height: 16),
                          for (final r in _allCats ? catRows : catRows.take(_rowsShown)) _barRow(r, categoryColor(r.name), catRows.first.total),
                          if (catRows.length > _rowsShown) _showAll(_allCats, catRows.length, () => setState(() => _allCats = !_allCats)),
                        ],
                      ]),
                    ),
                    if (storeRows.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      AppCard(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Column(children: [
                          Padding(padding: const EdgeInsets.only(top: 8, bottom: 6), child: Row(children: [Text(tr('حسب المتجر', 'By store'), style: AppText.title), const Spacer(), Text(period, style: AppText.caption.copyWith(color: AppColors.textTertiary))])),
                          for (final (i, r) in (_allStores ? storeRows : storeRows.take(_rowsShown)).indexed) _barRow(r, const [Tone.primary, Tone.gold, Tone.indigo][i % 3].fg, storeRows.first.total, icon: Icons.storefront_outlined),
                          if (storeRows.length > _rowsShown) _showAll(_allStores, storeRows.length, () => setState(() => _allStores = !_allStores)),
                          const SizedBox(height: 4),
                        ]),
                      ),
                    ],
                    const SizedBox(height: 14),
                    AppButton(tr('نسخ ملخص التقرير', 'Copy report summary'), kind: ButtonKind.outline, icon: Icons.content_copy_rounded, onPressed: () {
                      final b = StringBuffer(tr('تقرير ضماني — $period\n', 'Damani report — $period\n'))
                        ..writeln(tr('إجمالي المشتريات: ${fmt(total)} ر.س', 'Total purchases: ${fmt(total)} SAR'))
                        ..writeln(tr('الضريبة المدفوعة: ${fmt(vat)} ر.س', 'VAT paid: ${fmt(vat)} SAR'))
                        ..writeln(tr('عدد الفواتير: ${items.length}', 'Invoices: ${items.length}'));
                      if (catRows.isNotEmpty) b.writeln(tr('\nحسب الفئة:', '\nBy category:'));
                      for (final r in catRows) {
                        b.writeln(tr('• ${r.name}: ${fmt(r.total)} ر.س (${(r.share * 100).round()}%)', '• ${label(r.name)}: ${fmt(r.total)} SAR (${(r.share * 100).round()}%)'));
                      }
                      if (storeRows.isNotEmpty) b.writeln(tr('\nحسب المتجر:', '\nBy store:'));
                      for (final r in storeRows) {
                        b.writeln(tr('• ${r.name}: ${fmt(r.total)} ر.س · ${r.count} فاتورة', '• ${label(r.name)}: ${fmt(r.total)} SAR · ${nEn(r.count, 'invoice')}'));
                      }
                      Device.copy(context, b.toString(), message: tr('تم نسخ ملخص التقرير', 'Report summary copied'));
                    }),
                  ],
                ),
              ),
            ]),
          );
        },
      );

  Widget _kpi(IconData icon, String label, Widget value, Color bg, Color fg) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, size: 16, color: fg), const SizedBox(width: 6), Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: fg)))]),
          const SizedBox(height: 2),
          value,
        ]),
      );

  /// سطر في رسم الأعمدة الأفقي: الاسم والمبلغ، وتحته عمود طوله نسبةً لأكبر قيمة.
  Widget _barRow(SpendRow r, Color color, double max, {IconData? icon}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 6)],
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: label(r.name), style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                  TextSpan(text: '  ${r.count == 1 ? tr('فاتورة', '1 invoice') : tr('${r.count} فواتير', '${r.count} invoices')} · ${(r.share * 100).round()}%', style: AppText.caption.copyWith(fontSize: 11, color: AppColors.textTertiary)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Money(r.total, size: 13),
          ]),
          const SizedBox(height: 6),
          ProgressLine(value: max > 0 ? r.total / max : 0, color: color, height: 6),
        ]),
      );

  Widget _showAll(bool open, int n, VoidCallback onTap) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: onTap,
          icon: Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 18),
          label: Text(open ? tr('عرض أقل', 'Show less') : tr('عرض الكل ($n)', 'View all ($n)'), style: AppText.captionMedium.copyWith(color: AppColors.primary700)),
        ),
      );
}

/// بطاقة «المصاريف اليومية» في الإحصائيات: مجموع الشهر من رسائل البنك.
class ExpensesEntryCard extends StatelessWidget {
  const ExpensesEntryCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _build(context)); // const: ما ينرسم مع الشاشة لحاله

  Widget _build(BuildContext context) {
    final month = store.expensesIn(today.year, today.month).toList();
    final total = month.fold(0.0, (s, e) => s + e.amount);
    return AppCard(
      onTap: () => Navigator.of(context).pushNamed(Routes.expenses),
      child: Row(children: [
        const ProductTile(icon: Icons.sms_outlined, tone: Tone.gold, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('المصاريف اليومية', 'Daily expenses'), style: AppText.title),
            Text(month.isEmpty ? tr('سجّل مشترياتك من رسائل البنك وتتصنف لحالها', 'Log purchases from your bank messages, sorted automatically') : tr('${month.length} عملية في ${monthNames[today.month - 1]}', '${nEn(month.length, 'transaction')} in ${monthNames[today.month - 1]}'), style: AppText.caption),
          ]),
        ),
        if (month.isNotEmpty) Money(total, size: 15),
        Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
      ]),
    );
  }
}
