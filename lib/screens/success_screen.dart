import 'package:flutter/material.dart';

import '../data/cloud.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'missing_invoice.dart';

class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key, required this.productId});
  final String productId;
  @override
  Widget build(BuildContext context) {
    final p = store.byId(productId);
    if (p == null) return const MissingInvoice();
    Widget dot(double l, double t, double s, Color c, [bool bar = false]) => Positioned(
          left: l,
          top: t,
          child: Container(width: s, height: bar ? s * 2.4 : s, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(bar ? 2 : s))),
        );
    Widget cell(String l, String v, IconData i) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Icon(i, size: 20, color: AppColors.primary600),
              const SizedBox(height: 4),
              Text(l, style: AppText.caption),
              Text(v, style: AppText.title.copyWith(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        );
    final firstReminder = p.reminders.isEmpty ? null : p.reminders.reduce((a, b) => a > b ? a : b);
    final nav = Navigator.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(children: [
          // الرسمة تصغر على الجوالات القصيرة بدل ما تدف الأزرار برا الشاشة
          SizedBox(
            height: (box.maxHeight * 0.34).clamp(140.0, 290.0),
            child: FittedBox(
              child: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 360,
              height: 290,
              child: Stack(children: [
                dot(60, 70, 10, AppColors.gold500), dot(300, 60, 8, AppColors.chartIndigo), dot(86, 210, 7, AppColors.chartCoral), dot(272, 200, 10, AppColors.primary500),
                dot(40, 140, 6, AppColors.primary500, true), dot(316, 130, 6, AppColors.gold500, true), dot(250, 40, 6, AppColors.chartCoral, true), dot(120, 30, 7, AppColors.primary200),
                Positioned(left: 70, top: 40, child: Container(width: 220, height: 220, decoration: BoxDecoration(color: AppColors.primary50, shape: BoxShape.circle))),
                Positioned(left: 100, top: 70, child: Container(width: 160, height: 160, decoration: BoxDecoration(color: AppColors.primary100, shape: BoxShape.circle))),
                Positioned(
                  left: 125,
                  top: 95,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.4, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle, boxShadow: AppShadows.float),
                      child: const Icon(Icons.check_rounded, size: 64, color: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
          ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(children: [
              ListenableBuilder(
                listenable: Cloud.instance,
                builder: (context, _) => Text(
                  Cloud.instance.statusOf(p.id) == SaveResult.pending ? tr('انحفظت الفاتورة على جوالك', 'Invoice saved on this phone') : tr('تم حفظ الفاتورة بنجاح!', 'Invoice saved!'),
                  style: AppText.h1,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: tr('أضفنا ', 'We added ')),
                  TextSpan(text: p.name, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  TextSpan(text: firstReminder == null ? tr(' إلى فواتيرك.', ' to your invoices.') : tr(' إلى فواتيرك، وسنذكّرك قبل انتهاء الضمان بـ ${daysWord(firstReminder)}.', ' to your invoices, and we’ll remind you ${daysWord(firstReminder)} before the warranty ends.')),
                ]),
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(height: 23 / 14, color: AppColors.textSecondary),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                Row(children: [
                  ProductTile(icon: p.icon, tone: p.tone, size: 46),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis), Text('${p.store} · ${label(p.category)}', style: AppText.caption)])),
                  StatusBadge(status: p.status),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  cell(tr('المبلغ', 'Amount'), tr('${fmt(p.price)} ر.س', '${fmt(p.price)} SAR'), Icons.payments_outlined),
                  const SizedBox(width: 8),
                  cell(tr('الضمان', 'Warranty'), monthsWord(p.warrantyMonths), Icons.verified_user_outlined),
                  const SizedBox(width: 8),
                  cell(tr('ينتهي في', 'Ends'), tr(fmtMonth(p.ends), '${monthNamesShort[p.ends.month - 1]} ${p.ends.year}'), Icons.event_outlined),
                ]),
              ]),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: SyncStatusChip(productId: p.id)),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(children: [
              AppButton(tr('عرض الفاتورة', 'View invoice'), onPressed: () {
                nav.pushNamedAndRemoveUntil(Routes.home, (_) => false);
                nav.pushNamed(Routes.details, arguments: p.id);
              }),
              const SizedBox(height: 10),
              AppButton(tr('العودة للرئيسية', 'Back to Home'), kind: ButtonKind.ghost, onPressed: () => nav.pushNamedAndRemoveUntil(Routes.home, (_) => false, arguments: p.id)),
            ]),
          ),
        ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// حالة الحفظ في السحابة بكلام واضح: السيرفر أكّد، أو تنتظر النت (وتنرفع لحالها)، أو على الجوال بس.
class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({super.key, required this.productId});
  final String productId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Cloud.instance,
        builder: (context, _) {
          final cloud = Cloud.instance;
          final status = cloud.statusOf(productId);
          final (IconData icon, Color color, String text) = switch (status) {
            SaveResult.synced => (Icons.cloud_done_rounded, AppColors.success500, tr('محفوظة في حسابك — السيرفر أكّد الحفظ', 'Saved to your account — confirmed by the server')),
            SaveResult.pending => (Icons.cloud_upload_outlined, AppColors.gold500, tr('محفوظة على جوالك، وبترتفع لحسابك أول ما يرجع النت', 'Saved on this phone. It’ll sync to your account once you’re back online.')),
            SaveResult.local => (Icons.phone_iphone_rounded, AppColors.primary600, tr('محفوظة على جوالك', 'Saved on this phone')),
          };
          return Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(text, style: AppText.captionMedium)),
                if (status == SaveResult.pending)
                  TextButton(
                    onPressed: cloud.saveNow,
                    style: TextButton.styleFrom(minimumSize: const Size(48, 40)),
                    child: Text(tr('حاول الحين', 'Try now')),
                  ),
              ]),
            ),
          );
        },
      );
}
