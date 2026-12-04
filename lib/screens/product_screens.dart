import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/demo_data.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// تفاصيل المنتج والضمان.
class ProductDetailsScreen extends StatelessWidget {
  const ProductDetailsScreen({super.key, required this.product, this.isNew = false});
  final Product product;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final expiring = p.status == WarrantyStatus.expiring;
    final strong = expiring ? const Color(0xFFB86A04) : const Color(0xFF11803A);
    final remaining = expiring ? 0.06 : (isNew ? 0.999 : ((p.daysLeft ?? 365) / 730).clamp(0.05, 1.0));
    final ringValue = expiring ? '${p.daysLeft}' : isNew ? '24' : '${((p.daysLeft ?? 0) / 30).round()}';
    final ringLabel = expiring ? 'أيام متبقية' : 'شهرًا متبقيًا';

    Widget thumb(String label, bool receipt) => Expanded(
          child: Column(children: [
            Container(
              height: 96,
              decoration: BoxDecoration(color: receipt ? const Color(0xFFEFEDE6) : AppColors.primary50, borderRadius: BorderRadius.circular(14)),
              child: Stack(alignment: Alignment.center, children: [
                if (receipt)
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
                        QrImageView(data: 'DAMANI-${p.id}', size: 30, padding: EdgeInsets.zero),
                      ]),
                    ),
                  )
                else
                  Container(
                    width: 100,
                    height: 62,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(10)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const ShieldLogo(size: 18, white: true),
                      const SizedBox(height: 4),
                      Container(width: 50, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2))),
                      const SizedBox(height: 4),
                      Container(width: 34, height: 4, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2))),
                    ]),
                  ),
                PositionedDirectional(
                  end: 8,
                  top: 8,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.55), shape: BoxShape.circle),
                    child: const Icon(Icons.zoom_in_rounded, size: 16, color: Colors.white),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 6),
            Text(label, style: AppText.captionMedium),
          ]),
        );

    Widget contact(IconData icon, String label) => Expanded(
          child: Material(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(children: [Icon(icon, color: AppColors.primary600), const SizedBox(height: 6), Text(label, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary))]),
              ),
            ),
          ),
        );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const TopBar(title: 'تفاصيل المنتج', actions: [CircleIconButton(Icons.share_outlined), CircleIconButton(Icons.more_vert_rounded)]),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      ProductTile(icon: p.icon, tone: expiring ? Tone.warning : Tone.primary, size: 64, radius: 20),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, style: AppText.h3),
                          Text('${p.store} · ${p.category}', style: AppText.caption),
                          const SizedBox(height: 4),
                          StatusBadge(status: p.status, label: isNew ? 'ساري · أُضيف اليوم' : null),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: expiring ? AppColors.warning50 : AppColors.success50, borderRadius: BorderRadius.circular(18)),
                      child: Row(children: [
                        SizedBox(
                          width: 96,
                          height: 96,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: remaining),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, child) => CustomPaint(painter: RingPainter(value: v, color: expiring ? AppColors.warning500 : AppColors.success500), child: child),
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
                            Text('تاريخ الشراء', style: AppText.caption),
                            Text(p.bought ?? p.date, style: AppText.title.copyWith(fontSize: 14)),
                            const SizedBox(height: 8),
                            Text('ينتهي الضمان', style: AppText.caption),
                            Text(p.ends ?? '-', style: AppText.title.copyWith(fontSize: 14, color: strong)),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(expiring ? Icons.lightbulb_rounded : Icons.qr_code_scanner_rounded, size: 20, color: expiring ? AppColors.warning500 : AppColors.primary600),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          expiring
                              ? 'ضمانك ينتهي بعد ${p.daysLeft} أيام. إذا لاحظت أي مشكلة في الجهاز، اطلب الصيانة الآن مجانًا.'
                              : isNew
                                  ? 'أُضيفت هذه الفاتورة اليوم عبر مسح رمز QR'
                                  : 'الضمان ساري، وسنذكّرك قبل انتهائه بـ 30 يومًا.',
                          style: AppText.caption.copyWith(fontWeight: FontWeight.w500, height: 19 / 12, color: AppColors.textPrimary),
                        ),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 2),
                      child: Row(children: [const Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text('بيانات الفاتورة', style: AppText.title)]),
                    ),
                    InfoRow('المبلغ الإجمالي', valueWidget: Money(p.price, size: 14, decimals: 2)),
                    InfoRow('ضريبة القيمة المضافة', valueWidget: Money(p.vatAmount, size: 14, weight: FontWeight.w600, decimals: 2)),
                    InfoRow('رقم الفاتورة', valueWidget: Text(p.invoiceNo ?? '-', textDirection: TextDirection.ltr, style: AppText.bodyMedium)),
                    InfoRow('الرقم الضريبي للمتجر', valueWidget: Text(p.vatNo ?? '-', textDirection: TextDirection.ltr, style: AppText.bodyMedium)),
                    InfoRow('الرقم التسلسلي', last: true, valueWidget: Text(p.serial ?? '-', textDirection: TextDirection.ltr, style: AppText.bodyMedium)),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      const Icon(Icons.attach_file_rounded, size: 20, color: AppColors.primary600),
                      const SizedBox(width: 8),
                      Expanded(child: Text('المرفقات', style: AppText.title)),
                      Text('2 ملف', style: AppText.caption.copyWith(color: AppColors.textTertiary)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [thumb('صورة الفاتورة', true), const SizedBox(width: 12), thumb('بطاقة الضمان', false)]),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      const ProductTile(icon: Icons.storefront_outlined, size: 40),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.store, style: AppText.title), Text('مركز الصيانة · الرياض', style: AppText.caption)])),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [contact(Icons.call_rounded, 'اتصال'), const SizedBox(width: 8), contact(Icons.chat_rounded, 'واتساب'), const SizedBox(width: 8), contact(Icons.location_on_rounded, 'الموقع')]),
                  ]),
                ),
              ],
            ),
          ),
          BottomActionBar(
            child: Row(children: [
              Expanded(
                child: AppButton(
                  expiring ? 'طلب صيانة / ضمان' : 'طلب صيانة',
                  icon: Icons.build_outlined,
                  onPressed: () => Navigator.of(context).pushNamed(Routes.claim),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: AppColors.primary50,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {},
                  child: const SizedBox.square(dimension: 52, child: Icon(Icons.ios_share_rounded, color: AppColors.primary700)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
