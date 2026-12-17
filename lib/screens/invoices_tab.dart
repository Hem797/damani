import 'package:flutter/material.dart';

import '../data/store.dart';
import '../data/text_clean.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'add_invoice.dart';

enum _Sort { newest, oldest, priceHigh, endingSoon }

class InvoicesTab extends StatefulWidget {
  const InvoicesTab({super.key});
  @override
  State<InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends State<InvoicesTab> {
  int _filter = 0; // 0 الكل · 1 ساري · 2 قريب · 3 منتهي
  String _q = '';
  String? _category;
  _Sort _sort = _Sort.newest;

  bool _match(Product p) {
    final okFilter = switch (_filter) {
      1 => p.status == WarrantyStatus.active,
      2 => p.status == WarrantyStatus.expiring,
      3 => p.status == WarrantyStatus.expired,
      _ => true,
    };
    final q = _q;
    final okQ = q.isEmpty || [p.name, p.store, p.category, label(p.category), p.serial ?? '', p.invoiceNo ?? ''].any((s) => s.toLowerCase().contains(q.toLowerCase()));
    return okFilter && okQ && (_category == null || p.category == _category);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final items = store.products.where(_match).toList();
          switch (_sort) {
            case _Sort.newest:
              items.sort((a, b) => b.purchased.compareTo(a.purchased));
            case _Sort.oldest:
              items.sort((a, b) => a.purchased.compareTo(b.purchased));
            case _Sort.priceHigh:
              items.sort((a, b) => b.price.compareTo(a.price));
            case _Sort.endingSoon:
              items.sort((a, b) => a.ends.compareTo(b.ends));
          }
          final byDate = _sort == _Sort.newest || _sort == _Sort.oldest;
          final groups = <String, List<Product>>{};
          final attention = items.where((p) => p.status == WarrantyStatus.expiring).toList();
          if (byDate && attention.isNotEmpty && _filter != 2) groups['attention'] = attention;
          for (final p in items) {
            if (byDate && groups.containsKey('attention') && p.status == WarrantyStatus.expiring) continue;
            groups.putIfAbsent(byDate ? p.monthLabel : '', () => []).add(p);
          }
          final all = store.products;
          final expiringCount = store.count(WarrantyStatus.expiring);
          return SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('فواتيري', 'Invoices'), style: AppText.h1),
                      Text(tr('${all.length} فاتورة · ${store.underWarranty} منتج تحت الضمان', '${nEn(all.length, 'invoice')} · ${nEn(store.underWarranty, 'product')} under warranty'), style: AppText.caption),
                    ]),
                  ),
                  PopupMenuButton<_Sort>(
                    tooltip: tr('ترتيب', 'Sort'),
                    initialValue: _sort,
                    onSelected: (v) => setState(() => _sort = v),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    itemBuilder: (_) => [
                      for (final (v, l) in [(_Sort.newest, tr('الأحدث أولًا', 'Newest first')), (_Sort.oldest, tr('الأقدم أولًا', 'Oldest first')), (_Sort.priceHigh, tr('الأعلى سعرًا', 'Highest price')), (_Sort.endingSoon, tr('الأقرب انتهاءً', 'Ending soonest'))])
                        PopupMenuItem(value: v, child: Row(children: [Icon(v == _sort ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 18, color: AppColors.primary600), const SizedBox(width: 10), Text(l, style: AppText.bodyMedium)])),
                    ],
                    child: IgnorePointer(child: CircleIconButton(Icons.swap_vert_rounded, label: null)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                child: Column(children: [
                  Container(
                    height: 50,
                    padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
                    child: Row(children: [
                      Icon(Icons.search_rounded, color: AppColors.textTertiary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          inputFormatters: const [LatinDigitsFormatter()],
                          onChanged: (v) => setState(() => _q = v.trim()),
                          style: AppText.body,
                          decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: tr('ابحث باسم المنتج أو المتجر', 'Search by product or store'), hintStyle: AppText.body.copyWith(color: AppColors.textTertiary)),
                        ),
                      ),
                      Container(width: 1, height: 22, color: AppColors.border),
                      PopupMenuButton<String?>(
                        tooltip: tr('الفئة', 'Category'),
                        onSelected: (v) => setState(() => _category = v == '' ? null : v),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        itemBuilder: (_) => [
                          for (final c in ['', ...categories])
                            PopupMenuItem(
                              value: c,
                              child: Row(children: [
                                Icon((_category ?? '') == c ? Icons.check_circle_rounded : Icons.circle_outlined, size: 18, color: AppColors.primary600),
                                const SizedBox(width: 10),
                                Text(c.isEmpty ? tr('كل الفئات', 'All categories') : label(c), style: AppText.bodyMedium),
                              ]),
                            ),
                        ],
                        icon: Badge(isLabelVisible: _category != null, smallSize: 8, backgroundColor: AppColors.gold500, child: Icon(Icons.tune_rounded, color: AppColors.primary600)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    for (final (i, l, c) in [
                      (0, tr('الكل', 'All'), all.length),
                      (1, tr('ساري', 'Active'), store.count(WarrantyStatus.active)),
                      (2, tr('قريب', 'Expiring'), expiringCount),
                      (3, tr('منتهي', 'Expired'), store.count(WarrantyStatus.expired)),
                    ]) ...[
                      if (i > 0) const SizedBox(width: 6),
                      // الكلمة الأطول تاخذ مكان أكبر
                      Expanded(flex: l.length + 5, child: SelectChip(l, count: c, selected: _filter == i, expand: true, onTap: () => setState(() => _filter = i))),
                    ],
                  ]),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 130),
                  children: [
                    if (groups.containsKey('attention')) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: AppColors.warning50, borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          const Icon(Icons.notification_important_rounded, color: AppColors.warning500),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              attention.length == 1 ? tr('منتج واحد ينتهي ضمانه خلال 30 يومًا', '1 product’s warranty ends within 30 days') : attention.length == 2 ? tr('منتجان ينتهي ضمانهما خلال 30 يومًا', '2 products’ warranties end within 30 days') : tr('${attention.length} منتجات ينتهي ضمانها خلال 30 يومًا', '${attention.length} products’ warranties end within 30 days'),
                              style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.warningText),
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (groups.isEmpty)
                      all.isEmpty
                          ? EmptyState(icon: Icons.receipt_long_outlined, title: tr('ما عندك فواتير للحين', 'No invoices yet'), sub: tr('أول فاتورة تضيفها بتظهر هنا', 'Your first invoice will show up here'), action: tr('إضافة فاتورة', 'Add invoice'), onAction: () => showAddInvoiceSheet(context))
                          : EmptyState(icon: Icons.search_off_rounded, title: tr('ما فيه فواتير تطابق البحث', 'No matching invoices'), sub: tr('جرّب كلمة ثانية أو غيّر الفلتر', 'Try another word or change the filter')),
                    for (final e in groups.entries) ...[
                      if (e.key.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
                          child: Row(children: [
                            Text(e.key == 'attention' ? tr('يحتاج انتباهك', 'Needs attention') : e.key, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600)),
                            const Spacer(),
                            if (e.key != 'attention') Money(e.value.fold(0.0, (s, p) => s + p.price), size: 12, weight: FontWeight.w600, color: AppColors.textSecondary, currencySize: 10),
                          ]),
                        ),
                      AppCard(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(children: [
                          for (var i = 0; i < e.value.length; i++)
                            InvoiceRow(e.value[i], last: i == e.value.length - 1, onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: e.value[i].id)),
                        ]),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ]),
          );
        },
      );
}
