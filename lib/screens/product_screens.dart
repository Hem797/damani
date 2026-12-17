import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/device.dart';
import '../data/premium.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import '../data/text_clean.dart';
import 'main_shell.dart' show EmptyState;

/// تفاصيل المنتج والضمان.
class ProductDetailsScreen extends StatelessWidget {
  const ProductDetailsScreen({super.key, required this.productId});
  final String productId;

  String _summary(Product p) => [
        '🧾 ${p.name}',
        tr('المتجر: ${p.store}', 'Store: ${p.store}'),
        tr('تاريخ الشراء: ${fmtDate(p.purchased)}', 'Purchase date: ${fmtDate(p.purchased)}'),
        tr('المبلغ: ${fmt(p.price, 2)} ر.س', 'Amount: ${fmt(p.price, 2)} SAR'),
        if (p.invoiceNo != null) tr('رقم الفاتورة: ${p.invoiceNo}', 'Invoice number: ${p.invoiceNo}'),
        if (p.serial != null) tr('الرقم التسلسلي: ${p.serial}', 'Serial number: ${p.serial}'),
        tr('الضمان: ${monthsWord(p.warrantyMonths)} — ينتهي ${fmtDate(p.ends)}', 'Warranty: ${monthsWord(p.warrantyMonths)} — ends ${fmtDate(p.ends)}'),
        tr('— من تطبيق ضماني', '— From the Damani app'),
      ].join('\n');

  Future<void> _delete(BuildContext context, Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(tr('حذف الفاتورة؟', 'Delete invoice?'), style: AppText.h3),
        content: Text(tr('بتنحذف فاتورة «${p.name}» وتنبيهاتها نهائيًا.', 'The invoice for “${p.name}” and its reminders will be permanently deleted.'), style: AppText.body),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('حذف', 'Delete'), style: TextStyle(color: AppColors.dangerText, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    store.remove(p.id);
    Device.toast(context, tr('تم حذف الفاتورة', 'Invoice deleted'), icon: Icons.delete_outline_rounded);
  }

  Future<void> _editSerial(BuildContext context, Product p) async {
    final c = TextEditingController(text: p.serial ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(tr('الرقم التسلسلي', 'Serial number'), style: AppText.h3),
        content: TextField(controller: c, autofocus: true, maxLength: TextLimits.serial, inputFormatters: const [LatinDigitsFormatter()], decoration: const InputDecoration(counterText: ''), textDirection: TextDirection.ltr, style: AppText.bodyMedium, onSubmitted: (v) => Navigator.of(ctx).pop(v)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    final now = store.byId(p.id); // ممكن تغيّرت (من جوالك الثاني) والنافذة مفتوحة
    if (v != null && now != null) store.update(now.copyWith(serial: cleanText(v, max: TextLimits.serial)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final p = store.byId(productId);
          if (p == null) {
            return Scaffold(
              body: SafeArea(child: Column(children: [TopBar(title: tr('تفاصيل المنتج', 'Product details')), Expanded(child: Center(child: EmptyState(icon: Icons.search_off_rounded, title: tr('ما لقينا هذي الفاتورة', 'We couldn’t find this invoice'))))])),
            );
          }
          return _build(context, p);
        },
      );

  Widget _build(BuildContext context, Product p) {
    final status = p.status;
    final expiring = status == WarrantyStatus.expiring;
    final expired = status == WarrantyStatus.expired;
    final isNew = p.addedToday;
    final strong = expired ? AppColors.dangerText : expiring ? AppColors.warningText : AppColors.successText;
    final ringColor = expired ? AppColors.danger500 : expiring ? AppColors.warning500 : AppColors.success500;
    final panelColor = expired ? AppColors.danger50 : expiring ? AppColors.warning50 : AppColors.success50;
    final remaining = expired ? 0.0 : (p.daysLeft / p.totalDays).clamp(0.03, 1.0);
    final monthsLeft = (p.daysLeft / 30.4).floor();
    final ringValue = expired ? '0' : (expiring || monthsLeft < 1) ? '${p.daysLeft}' : '$monthsLeft';
    final ringLabel = expired ? tr('الضمان منتهي', 'Warranty expired') : (expiring || monthsLeft < 1) ? daysLeftLabel(p.daysLeft) : monthsLeftLabel(monthsLeft);
    final openClaim = store.openClaimFor(p.id);
    final returnLeft = p.returnDaysLeft;
    final tip = expired
        ? tr('انتهى الضمان في ${fmtDate(p.ends)}. تقدر تحتفظ بالفاتورة للرجوع لها، أو تحذفها.', 'The warranty ended on ${fmtDate(p.ends)}. You can keep the invoice for your records or delete it.')
        : expiring
            ? tr('ضمانك ينتهي بعد ${daysWord(p.daysLeft)}. إذا لاحظت أي مشكلة في الجهاز، اطلب الصيانة الآن مجانًا.', 'Your warranty ends in ${daysWord(p.daysLeft)}. If you’ve noticed any problem, request a free repair now.')
            : isNew
                ? (p.fromQr ? tr('أُضيفت هذه الفاتورة اليوم عبر مسح رمز QR', 'You added this invoice today by scanning its QR code') : tr('أُضيفت هذه الفاتورة اليوم', 'You added this invoice today'))
                : p.reminders.isEmpty
                    ? tr('الضمان ساري حتى ${fmtDate(p.ends)}.', 'The warranty is active until ${fmtDate(p.ends)}.')
                    : tr('الضمان ساري، وسنذكّرك قبل انتهائه بـ ${daysWord(p.reminders.reduce((a, b) => a > b ? a : b))}.', 'The warranty is active, and we’ll remind you ${daysWord(p.reminders.reduce((a, b) => a > b ? a : b))} before it ends.');

    void attach(Product Function(Product now) change) {
      final now = store.byId(p.id); // ممكن تغيّرت (من جوالك الثاني) وهو يختار الصورة
      if (now != null) store.update(change(now));
    }

    Widget thumb(String label, String? path, bool receipt, ValueChanged<String> onAdd) {
      Future<void> open() async {
        if (path != null) return showImageViewer(context, path);
        final picked = await Device.pickImageWithSheet(context, title: label);
        if (picked != null) onAdd(picked);
      }

      return Expanded(
          child: Column(children: [
            Semantics(
              container: true,
              button: true,
              label: path != null ? tr('$label، اضغط للتكبير', '$label, tap to enlarge') : tr('إضافة $label', 'Add: $label'),
              excludeSemantics: true,
              onTap: open,
              child: GestureDetector(
              onTap: open,
              child: Container(
                height: 96,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: receipt ? const Color(0xFFEFEDE6) : AppColors.primary50, borderRadius: BorderRadius.circular(14)),
                child: path != null
                    ? Stack(fit: StackFit.expand, children: [
                        AttachmentImage(path),
                        PositionedDirectional(
                          end: 8,
                          top: 8,
                          child: Container(width: 26, height: 26, decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.55), shape: BoxShape.circle), child: const Icon(Icons.zoom_in_rounded, size: 16, color: Colors.white)),
                        ),
                      ])
                    : receipt && p.fromQr
                        ? Stack(alignment: Alignment.center, children: [
                            Positioned(
                              bottom: 0,
                              child: Container(
                                width: 60,
                                height: 86,
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(color: Color(0xFFFBFAF6), borderRadius: BorderRadius.vertical(top: Radius.circular(4))),
                                child: Column(children: [
                                  Container(width: 30, height: 4, decoration: BoxDecoration(color: const Color(0xFFC9C4B8), borderRadius: BorderRadius.circular(2))),
                                  const SizedBox(height: 4),
                                  for (final w in const [48.0, 48.0, 36.0]) Container(width: w, height: 2, margin: const EdgeInsets.only(bottom: 3), color: const Color(0xFFE2DED4)),
                                  QrImageView(data: DemoData.zatcaQr(seller: p.store, vatNo: p.vatNo ?? '', time: p.purchased.toUtc().toIso8601String().split('.').first, total: p.price.toStringAsFixed(2), vat: p.vatAmount.toStringAsFixed(2)), size: 30, padding: EdgeInsets.zero),
                                ]),
                              ),
                            ),
                          ])
                        : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.add_a_photo_outlined, color: AppColors.primary600),
                            const SizedBox(height: 4),
                            Text(tr('إضافة', 'Add'), style: AppText.label.copyWith(fontSize: 11, color: AppColors.primary600)),
                          ]),
              ),
            )),
            const SizedBox(height: 6),
            ExcludeSemantics(child: Text(label, style: AppText.captionMedium)),
          ]),
        );
    }

    Widget contact(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Material(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(children: [Icon(icon, color: AppColors.primary600), const SizedBox(height: 6), Text(label, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary))]),
              ),
            ),
          ),
        );

    final attachments = [p.invoiceImage, p.warrantyImage].whereType<String>().length + (p.fromQr && p.invoiceImage == null ? 1 : 0);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('تفاصيل المنتج', 'Product details'), actions: [
            CircleIconButton(Icons.share_outlined, label: tr('مشاركة', 'Share'), onTap: () => Device.whatsapp(_summary(p))),
            PopupMenuButton<int>(
              tooltip: tr('المزيد', 'More'),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              onSelected: (v) => switch (v) {
                0 => Device.copy(context, _summary(p), message: tr('تم نسخ بيانات الفاتورة', 'Invoice details copied')),
                1 => _editSerial(context, p),
                _ => _delete(context, p),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 0, child: Row(children: [const Icon(Icons.content_copy_rounded, size: 20), const SizedBox(width: 10), Text(tr('نسخ البيانات', 'Copy details'), style: AppText.bodyMedium)])),
                PopupMenuItem(value: 1, child: Row(children: [const Icon(Icons.tag_rounded, size: 20), const SizedBox(width: 10), Text(tr('تعديل الرقم التسلسلي', 'Edit serial number'), style: AppText.bodyMedium)])),
                PopupMenuItem(value: 2, child: Row(children: [const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.danger500), const SizedBox(width: 10), Text(tr('حذف الفاتورة', 'Delete invoice'), style: AppText.bodyMedium.copyWith(color: AppColors.danger500))])),
              ],
              child: IgnorePointer(child: CircleIconButton(Icons.more_vert_rounded, label: null)),
            ),
          ]),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                if (openClaim != null) ...[
                  Material(
                    color: AppColors.gold100,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(context).pushNamed(Routes.tracking, arguments: openClaim.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(children: [
                          Icon(Icons.build_circle_outlined, color: AppColors.gold700),
                          const SizedBox(width: 10),
                          Expanded(child: Text(tr('طلب صيانة مفتوح: ${claimStages[openClaim.stage]}', 'Open repair request: ${claimStages[openClaim.stage]}'), style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.gold700))),
                          Icon(Icons.chevron_right_rounded, color: AppColors.gold700),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      ProductTile(icon: p.icon, tone: p.tone, size: 64, radius: 20),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, style: AppText.h3),
                          Text('${p.store} · ${label(p.category)}', style: AppText.caption),
                          const SizedBox(height: 4),
                          StatusBadge(status: status, label: isNew && status == WarrantyStatus.active ? tr('ساري · أُضيف اليوم', 'Active · added today') : null),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: panelColor, borderRadius: BorderRadius.circular(18)),
                      child: Row(children: [
                        SizedBox(
                          width: 96,
                          height: 96,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: remaining),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, child) => CustomPaint(painter: RingPainter(value: v, color: ringColor), child: child),
                            child: Center(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Text(ringValue, style: AppText.h1.copyWith(fontSize: 26, height: 1.15, color: strong)),
                                Text(ringLabel, style: AppText.label.copyWith(fontSize: 10, color: strong)),
                              ]),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr('تاريخ الشراء', 'Purchase date'), style: AppText.caption),
                            Text(fmtDate(p.purchased), style: AppText.title.copyWith(fontSize: 14)),
                            const SizedBox(height: 8),
                            Text(expired ? tr('انتهى الضمان', 'Warranty ended') : tr('ينتهي الضمان', 'Warranty ends'), style: AppText.caption),
                            Text(fmtDate(p.ends), style: AppText.title.copyWith(fontSize: 14, color: strong)),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(expiring ? Icons.lightbulb_rounded : expired ? Icons.info_outline_rounded : Icons.qr_code_scanner_rounded, size: 20, color: expiring ? AppColors.warning500 : expired ? AppColors.danger500 : AppColors.primary600),
                      const SizedBox(width: 10),
                      Expanded(child: Text(tip, style: AppText.caption.copyWith(fontWeight: FontWeight.w500, height: 19 / 12, color: AppColors.textPrimary))),
                    ]),
                    if (returnLeft != null) ...[
                      const SizedBox(height: 10),
                      Row(children: [
                        const Icon(Icons.assignment_return_outlined, size: 20, color: AppColors.chartIndigo),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tr('باقي ${daysWord(returnLeft)} على مهلة الاسترجاع', '${daysWord(returnLeft)} left to return it'), style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: AppColors.chartIndigo))),
                      ]),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 2),
                      child: Row(children: [Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text(tr('بيانات الفاتورة', 'Invoice details'), style: AppText.title)]),
                    ),
                    InfoRow(tr('المبلغ الإجمالي', 'Total amount'), valueWidget: Money(p.price, size: 14, decimals: 2)),
                    InfoRow(tr('ضريبة القيمة المضافة', 'VAT'), valueWidget: Money(p.vatAmount, size: 14, weight: FontWeight.w600, decimals: 2)),
                    InfoRow(tr('مدة الضمان', 'Warranty period'), valueWidget: Text(monthsWord(p.warrantyMonths), style: AppText.bodyMedium)),
                    InfoRow(tr('رقم الفاتورة', 'Invoice number'), valueWidget: Text(p.invoiceNo ?? '-', textDirection: TextDirection.ltr, style: AppText.bodyMedium)),
                    InfoRow(tr('الرقم الضريبي للمتجر', 'Store VAT number'), valueWidget: Text(p.vatNo ?? '-', textDirection: TextDirection.ltr, style: AppText.bodyMedium)),
                    InfoRow(tr('الرقم التسلسلي', 'Serial number'), last: true, valueWidget: Text(p.serial?.isNotEmpty == true ? p.serial! : '-', textDirection: TextDirection.ltr, style: AppText.bodyMedium)),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      Icon(Icons.attach_file_rounded, size: 20, color: AppColors.primary600),
                      const SizedBox(width: 8),
                      Expanded(child: Text(tr('المرفقات', 'Attachments'), style: AppText.title)),
                      Text(attachments == 0 ? tr('لا يوجد', 'None') : attachments == 1 ? tr('ملف واحد', '1 file') : tr('$attachments ملف', '$attachments files'), style: AppText.caption.copyWith(color: AppColors.textTertiary)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      thumb(tr('صورة الفاتورة', 'Invoice photo'), p.invoiceImage, true, (x) => attach((now) => now.copyWith(invoiceImage: x))),
                      const SizedBox(width: 12),
                      thumb(tr('بطاقة الضمان', 'Warranty card'), p.warrantyImage, false, (x) => attach((now) => now.copyWith(warrantyImage: x))),
                    ]),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      const ProductTile(icon: Icons.storefront_outlined, size: 40),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.store, style: AppText.title), Text(p.vatNo == null ? tr('المتجر', 'Store') : tr('رقم ضريبي موثّق', 'Verified VAT number'), style: AppText.caption)])),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      contact(Icons.location_on_rounded, tr('الموقع', 'Map'), () => Device.maps(p.store)),
                      const SizedBox(width: 8),
                      contact(Icons.chat_rounded, tr('واتساب', 'WhatsApp'), () => Device.whatsapp(_summary(p))),
                      const SizedBox(width: 8),
                      contact(Icons.content_copy_rounded, tr('نسخ', 'Copy'), () => Device.copy(context, _summary(p), message: tr('تم نسخ بيانات الفاتورة', 'Invoice details copied'))),
                    ]),
                  ]),
                ),
                if (Premium.canUse(Feature.resalePage)) ...[
                  const SizedBox(height: 14),
                  AppCard(
                    onTap: () => Navigator.of(context).pushNamed(Routes.resale, arguments: p.id),
                    child: Row(children: [
                      const ProductTile(icon: Icons.sell_outlined, tone: Tone.gold, size: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr('اعرضه للبيع', 'Sell it'), style: AppText.title),
                          Text(tr('صورة نظيفة فيها الضمان المتبقي، بدون بياناتك', 'A clean image showing the remaining warranty, without your details'), style: AppText.caption),
                        ]),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                    ]),
                  ),
                ],
              ],
            ),
          ),
          BottomActionBar(
            child: Row(children: [
              Expanded(
                child: openClaim != null
                    ? AppButton(tr('متابعة طلب الصيانة', 'Track repair request'), icon: Icons.update_rounded, onPressed: () => Navigator.of(context).pushNamed(Routes.tracking, arguments: openClaim.id))
                    : AppButton(expiring ? tr('طلب صيانة / ضمان', 'Request warranty repair') : tr('طلب صيانة', 'Request repair'), icon: Icons.build_outlined, onPressed: () => Navigator.of(context).pushNamed(Routes.claim, arguments: p.id)),
              ),
              const SizedBox(width: 10),
              Material(
                color: AppColors.primary50,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Device.whatsapp(_summary(p)),
                  child: SizedBox.square(dimension: 52, child: Icon(Icons.ios_share_rounded, semanticLabel: tr('مشاركة', 'Share'), color: AppColors.primary700)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
