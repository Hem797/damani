import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cloud.dart';
import '../data/device.dart';
import '../data/store.dart';
import '../data/text_clean.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({super.key, this.draft, this.returnOnSave = false});
  final InvoiceDraft? draft;

  /// بعد الحفظ يرجع للشاشة اللي قبله (برقم الفاتورة) بدل شاشة «تم» — للاستيراد من الإيميل.
  final bool returnOnSave;
  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  late final InvoiceDraft _d = widget.draft ?? const InvoiceDraft();
  late final bool _qr = _d.fromQr;
  late final _name = TextEditingController(text: cleanText(_d.name, max: TextLimits.name));
  final _serial = TextEditingController();
  late final _invoiceNo = TextEditingController(text: cleanText(_d.invoiceNo, max: TextLimits.invoiceNo));
  late final _store = TextEditingController(text: _d.store ?? '');
  late final _total = TextEditingController(text: _d.total == null ? '' : _d.total!.toStringAsFixed(2));
  late DateTime _date = _d.date ?? DateTime.now();
  late String? _invoiceImage = _d.image;
  String? _warrantyImage;
  int _category = 0;
  int _warrantyMonths = 24;
  bool _remind = true;
  /// مدة الاسترجاع بالأيام (0 = بدون). الافتراضي 7 أيام (المعتاد في المتاجر بالسعودية).
  int _returnDays = 7;
  static const _returnPresets = [3, 7, 14, 30];
  static const maxReturnDays = 365;
  final _reminders = {30: true, 7: true, 1: true};
  bool _tried = false;

  static const _presets = [6, 12, 24];

  @override
  void dispose() {
    for (final c in [_name, _serial, _invoiceNo, _store, _total]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _price => double.tryParse(toLatinDigits(_total.text).replaceAll(',', '').trim());
  DateTime get _ends => DateTime(_date.year, _date.month + _warrantyMonths, _date.day);

  Future<void> _pickDate() async {
    // التاريخ من الرمز أو الإيميل ممكن يكون أقدم من 2010 أو بعد الحين بدقايق: التقويم ما يفتح لو البداية برا حدوده
    final first = DateTime(2010), last = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date.isBefore(first) ? first : _date.isAfter(last) ? last : _date, firstDate: first, lastDate: last);
    if (d != null) setState(() => _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute));
  }

  Future<void> _customWarranty() async {
    final m = await showSheet<int>(
      context,
      (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('مدة الضمان', 'Warranty period'), style: AppText.h3),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final m in const [1, 3, 18, 36, 48, 60, 120]) SelectChip(monthsWord(m), selected: _warrantyMonths == m, onTap: () => Navigator.of(ctx).pop(m)),
            ]),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
    if (m != null) setState(() => _warrantyMonths = m);
  }

  bool _saving = false;

  /// رقم يدوي لمدة الاسترجاع (1–365 يوم).
  Future<void> _pickReturnDays() async {
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => ReturnDaysDialog(initial: _returnDays > 0 && !_returnPresets.contains(_returnDays) ? _returnDays : null, max: maxReturnDays),
    );
    if (picked != null && mounted) setState(() => _returnDays = picked);
  }

  Future<void> _save() async {
    if (_saving) return; // ضغطتين ورا بعض ما تسوي فاتورتين
    setState(() => _tried = true);
    final price = _price;
    final name = cleanText(_name.text, max: TextLimits.name), shop = cleanText(_store.text, max: TextLimits.store);
    if (name.isEmpty || shop.isEmpty || price == null || !(price > 0 && price <= DemoData.maxAmount)) {
      Device.toast(context, tr('أكمل الحقول المطلوبة: اسم المنتج والمتجر والمبلغ', 'Fill in the required fields: product name, store and amount'), icon: Icons.error_outline_rounded);
      return;
    }
    final p = Product(
      id: store.newId(),
      name: name,
      store: shop,
      category: categories[_category],
      price: price,
      vat: _d.vat != null && _d.vat!.isFinite && _d.vat! >= 0 && _d.vat! <= price ? _d.vat : null,
      purchased: _date,
      warrantyMonths: _warrantyMonths,
      addedAt: DateTime.now(),
      returnDays: _returnDays.clamp(0, maxReturnDays),
      invoiceNo: cleanOptional(_invoiceNo.text, max: TextLimits.invoiceNo),
      vatNo: cleanOptional(_d.vatNo, max: TextLimits.vatNo), // من رمز QR (مصدر خارجي)
      serial: cleanOptional(_serial.text, max: TextLimits.serial),
      invoiceImage: _invoiceImage,
      warrantyImage: _warrantyImage,
      reminders: _remind ? [for (final e in _reminders.entries) if (e.value) e.key] : const [],
      fromQr: _qr,
    );
    // تنحفظ على الجوال أول (ما تضيع لو النت انقطع)، وبعدين ننتظر تأكيد السيرفر قبل شاشة «تم».
    setState(() => _saving = true);
    final nav = Navigator.of(context);
    store.add(p);
    if (_d.expenseId case final id?) store.dismissHint(id);
    await Cloud.instance.saveNow();
    if (!mounted) return;
    if (widget.returnOnSave) {
      nav.pop(p.id);
    } else {
      nav.pushReplacementNamed(Routes.success, arguments: p.id);
    }
  }

  Widget _auto(String label, String value, {bool last = false, bool ltr = false}) => InfoRow(
        label,
        last: last,
        valueWidget: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(value, textDirection: ltr ? TextDirection.ltr : null, style: AppText.title.copyWith(fontSize: 14)),
          const SizedBox(width: 6),
          Icon(Icons.check_circle_rounded, size: 16, color: AppColors.primary500),
        ]),
      );

  Widget _field(TextEditingController c, String label, IconData icon,
      {String? hint, bool required = false, TextInputType? keyboard, String? suffix, int maxLength = TextLimits.name, TextInputFormatter formatter = const LatinDigitsFormatter()}) {
    final error = required && _tried && c.text.trim().isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: AppText.captionMedium),
      const SizedBox(height: 6),
      TextField(
        controller: c,
        keyboardType: keyboard,
        maxLength: maxLength,
        inputFormatters: [formatter],
        onChanged: (_) => setState(() {}),
        style: AppText.bodyMedium,
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: AppText.bodyMedium.copyWith(color: AppColors.textTertiary),
          prefixIcon: Icon(icon, size: 20, color: AppColors.textTertiary),
          suffixText: suffix,
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: error ? AppColors.danger500 : AppColors.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.primary500, width: 1.5)),
        ),
      ),
    ]);
  }

  Widget _photoTile(String title, String sub, String? path, ValueChanged<String> onPicked) => Material(
        color: AppColors.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: AppColors.primary300, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final p = await Device.pickImageWithSheet(context, title: title);
            if (p != null) onPicked(p);
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: path == null ? ColoredBox(color: AppColors.surface, child: Icon(Icons.add_a_photo_outlined, color: AppColors.primary600)) : AttachmentImage(path),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.title.copyWith(fontSize: 14)),
                  Text(path == null ? sub : tr('تمت الإضافة · اضغط للتغيير', 'Added · tap to change'), style: AppText.caption.copyWith(color: path == null ? null : AppColors.successText)),
                ]),
              ),
              if (path != null) const Icon(Icons.check_circle_rounded, color: AppColors.success500),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final presetIndex = _presets.indexOf(_warrantyMonths);
    final wLabels = [tr('6 أشهر', '6 months'), tr('سنة', '1 year'), tr('سنتان', '2 years'), presetIndex < 0 ? monthsWord(_warrantyMonths) : tr('مخصص', 'Custom')];
    final selected = presetIndex < 0 ? 3 : presetIndex;
    final electronic = _category <= 1;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('بيانات الفاتورة', 'Invoice details'), subtitle: _qr ? tr('الخطوة الأخيرة', 'Last step') : tr('إدخال الفاتورة', 'Add invoice')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.primary200)),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: AppColors.primary600, borderRadius: BorderRadius.circular(12)),
                      child: Icon(_qr ? Icons.auto_awesome_rounded : (_invoiceImage != null ? Icons.image_rounded : Icons.edit_note_rounded), color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_qr ? tr('تمت التعبئة تلقائيًا من رمز QR', 'Filled in from the QR code') : (_invoiceImage != null ? tr('صورة الفاتورة محفوظة', 'Invoice photo saved') : tr('إدخال يدوي', 'Manual entry')), style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary800)),
                        Text(_qr ? tr('راجع البيانات وأكمل معلومات المنتج', 'Check the details and add the product information') : tr('أكمل بيانات الفاتورة والمنتج', 'Fill in the invoice and product details'), style: AppText.caption.copyWith(color: AppColors.primary700)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                AppCard(
                  padding: _qr ? const EdgeInsets.fromLTRB(16, 6, 16, 6) : const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsets.only(top: _qr ? 10 : 0, bottom: _qr ? 2 : 14),
                      child: Row(children: [Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text(tr('بيانات الفاتورة', 'Invoice details'), style: AppText.title)]),
                    ),
                    if (_qr) ...[
                      _auto(tr('المتجر', 'Store'), _d.store ?? '-'),
                      if (_d.vatNo != null) _auto(tr('الرقم الضريبي', 'VAT number'), _d.vatNo!, ltr: true),
                      _auto(tr('التاريخ والوقت', 'Date and time'), '${fmtDate(_date)} · ${fmtTime(_date)}'),
                      _auto(tr('الإجمالي شامل الضريبة', 'Total including VAT'), tr('${fmt(_d.total ?? 0, 2)} ر.س', '${fmt(_d.total ?? 0, 2)} SAR')),
                      _auto(tr('ضريبة القيمة المضافة', 'VAT'), tr('${fmt(_d.vat ?? (_d.total ?? 0) * 15 / 115, 2)} ر.س', '${fmt(_d.vat ?? (_d.total ?? 0) * 15 / 115, 2)} SAR'), last: true),
                    ] else ...[
                      _field(_store, tr('المتجر', 'Store'), Icons.storefront_outlined, hint: tr('مثال: عالم التقنية', 'e.g. Tech World'), required: true),
                      const SizedBox(height: 14),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: _field(_total, tr('المبلغ الإجمالي', 'Total amount'), Icons.payments_outlined, hint: '0.00', required: true, maxLength: 12, keyboard: const TextInputType.numberWithOptions(decimal: true), suffix: tr('ر.س', 'SAR'), formatter: const DecimalDigitsFormatter())),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr('تاريخ الشراء', 'Purchase date'), style: AppText.captionMedium),
                            const SizedBox(height: 6),
                            Material(
                              color: AppColors.surface,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: AppColors.border)),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _pickDate,
                                child: SizedBox(
                                  height: 52,
                                  child: Row(children: [
                                    const SizedBox(width: 12),
                                    Icon(Icons.event_outlined, size: 20, color: AppColors.textTertiary),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(fmtDate(_date), style: AppText.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  ]),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      _field(_invoiceNo, tr('رقم الفاتورة (اختياري)', 'Invoice number (optional)'), Icons.numbers_rounded, hint: tr('مثال: INV-26-118842', 'e.g. INV-26-118842'), maxLength: TextLimits.invoiceNo),
                      const SizedBox(height: 14),
                      _photoTile(tr('صورة الفاتورة', 'Invoice photo'), tr('اختياري — نسخة واضحة تغنيك عن الورق', 'Optional — a clear copy means you won’t need the paper one'), _invoiceImage, (p) => setState(() => _invoiceImage = p)),
                    ],
                  ]),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Icon(Icons.inventory_2_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text(tr('معلومات المنتج', 'Product information'), style: AppText.title)]),
                    const SizedBox(height: 14),
                    _field(_name, tr('اسم المنتج', 'Product name'), iconFor(_name.text, categories[_category]), hint: tr('مثال: شاشة ألعاب 27 بوصة', 'e.g. 27-inch gaming monitor'), required: true),
                    const SizedBox(height: 14),
                    Text(tr('الفئة', 'Category'), style: AppText.captionMedium),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      for (var i = 0; i < categories.length; i++)
                        SelectChip(label(categories[i]), height: 34, selected: _category == i, icon: _category == i ? Icons.check_rounded : null, onTap: () => setState(() => _category = i)),
                    ]),
                    const SizedBox(height: 14),
                    Text(tr('مدة الضمان', 'Warranty period'), style: AppText.captionMedium),
                    const SizedBox(height: 8),
                    Container(
                      height: 48,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        for (var i = 0; i < wLabels.length; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: Semantics(
                              container: true,
                              button: true,
                              selected: selected == i,
                              child: GestureDetector(
                              onTap: () => i == 3 ? _customWarranty() : setState(() => _warrantyMonths = _presets[i]),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: selected == i ? AppColors.primaryFill : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: selected == i ? AppShadows.card : null),
                                child: FittedBox(fit: BoxFit.scaleDown, child: Text(wLabels[i], style: AppText.captionMedium.copyWith(fontSize: 13, fontWeight: selected == i ? FontWeight.w700 : FontWeight.w500, color: selected == i ? Colors.white : AppColors.textSecondary))),
                              ),
                            )),
                          ),
                        ],
                      ]),
                    ),
                    if (electronic && _warrantyMonths < 24) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(12)),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(Icons.info_rounded, size: 18, color: AppColors.gold700),
                          const SizedBox(width: 8),
                          Expanded(child: Text(tr('الحد الأدنى لضمان الأجهزة الكهربائية والإلكترونية في المملكة سنتان.', 'In Saudi Arabia, the minimum warranty for electrical and electronic devices is 2 years.'), style: AppText.caption.copyWith(fontWeight: FontWeight.w500, color: AppColors.gold700))),
                        ]),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(Icons.event_available_outlined, size: 18, color: AppColors.primary600),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [TextSpan(text: tr('ينتهي الضمان في ', 'Warranty ends on ')), TextSpan(text: fmtDate(_ends), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary700))]),
                          style: AppText.captionMedium.copyWith(fontSize: 13),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    _field(_serial, tr('الرقم التسلسلي (اختياري)', 'Serial number (optional)'), Icons.tag_rounded, hint: tr('مثال: GM27-QHD-77310', 'e.g. GM27-QHD-77310'), maxLength: TextLimits.serial),
                    const SizedBox(height: 14),
                    _photoTile(tr('صورة بطاقة الضمان', 'Warranty card photo'), tr('اختياري — تساعدك عند طلب الصيانة', 'Optional — helps when you request a repair'), _warrantyImage, (p) => setState(() => _warrantyImage = p)),
                  ]),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      Icon(Icons.notifications_active_outlined, size: 20, color: AppColors.primary600),
                      const SizedBox(width: 10),
                      Expanded(child: Text(tr('ذكّرني قبل انتهاء الضمان', 'Remind me before the warranty ends'), style: AppText.title.copyWith(fontSize: 14))),
                      AppToggle(label: tr('ذكّرني قبل انتهاء الضمان', 'Remind me before the warranty ends'), value: _remind, onChanged: (v) => setState(() => _remind = v)),
                    ]),
                    if (_remind) ...[
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, children: [
                        for (final d in const [30, 7, 1])
                          SelectChip(d == 30 ? tr('30 يوم', '30 days') : d == 7 ? tr('7 أيام', '7 days') : tr('يوم واحد', '1 day'), height: 32, selected: _reminders[d]!, icon: _reminders[d]! ? Icons.check_rounded : null, onTap: () => setState(() => _reminders[d] = !_reminders[d]!)),
                      ]),
                    ],
                    Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: AppColors.divider)),
                    Row(children: [
                      Icon(Icons.assignment_return_outlined, size: 20, color: AppColors.primary600),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('مدة الاسترجاع (اختياري)', 'Return period (optional)'), style: AppText.title.copyWith(fontSize: 14)),
                          Text(
                            _returnDays == 0 ? tr('بدون تنبيه استرجاع', 'No return reminder') : tr('${daysWord(_returnDays)} من تاريخ الشراء — ننبهك قبل نهايتها بيومين', '${daysWord(_returnDays)} from purchase — we’ll remind you 2 days before it ends'),
                            style: AppText.caption,
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      SelectChip(tr('بدون', 'None'), height: 32, selected: _returnDays == 0, onTap: () => setState(() => _returnDays = 0)),
                      for (final d in _returnPresets)
                        SelectChip(daysWord(d), height: 32, selected: _returnDays == d, icon: _returnDays == d ? Icons.check_rounded : null, onTap: () => setState(() => _returnDays = d)),
                      SelectChip(
                        _returnDays != 0 && !_returnPresets.contains(_returnDays) ? daysWord(_returnDays) : tr('عدد آخر', 'Other'),
                        height: 32,
                        selected: _returnDays != 0 && !_returnPresets.contains(_returnDays),
                        icon: Icons.edit_outlined,
                        onTap: _pickReturnDays,
                      ),
                    ]),
                  ]),
                ),
              ],
            ),
          ),
          BottomActionBar(child: AppButton(_saving ? tr('جاري الحفظ في حسابك...', 'Saving to your account...') : tr('حفظ الفاتورة', 'Save invoice'), icon: Icons.save_outlined, loading: _saving, onPressed: _save)),
        ]),
      ),
    );
  }
}

/// نافذة «عدد آخر» لمدة الاسترجاع: رقم من 1 لين [max].
class ReturnDaysDialog extends StatefulWidget {
  const ReturnDaysDialog({super.key, this.initial, this.max = 365});
  final int? initial;
  final int max;
  @override
  State<ReturnDaysDialog> createState() => _ReturnDaysDialogState();
}

class _ReturnDaysDialogState extends State<ReturnDaysDialog> {
  late final _ctrl = TextEditingController(text: widget.initial?.toString() ?? '');
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _done() {
    final n = int.tryParse(_ctrl.text.trim());
    if (n == null || n < 1 || n > widget.max) {
      setState(() => _error = tr('اكتب رقم من 1 إلى ${widget.max}', 'Enter a number from 1 to ${widget.max}'));
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('مدة الاسترجاع', 'Return period'), style: AppText.h3),
        content: TextField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 3,
          inputFormatters: const [IntDigitsFormatter()],
          textDirection: TextDirection.ltr,
          onSubmitted: (_) => _done(),
          decoration: InputDecoration(counterText: '', hintText: tr('عدد الأيام', 'Number of days'), suffixText: tr('يوم', 'days'), errorText: _error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('إلغاء', 'Cancel'))),
          TextButton(onPressed: _done, child: Text(tr('تم', 'Done'))),
        ],
      );
}
