import 'dart:async';

import 'package:flutter/material.dart';

import '../data/device.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'add_invoice.dart';
import 'expenses_screen.dart';
import 'sync_banner.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onTab});
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final recent = store.recent;
          final expiring = store.expiringSoon.take(2).toList();
          final unread = store.unreadCount;
          return SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Row(children: [
                  Semantics(
                    container: true,
                    button: true,
                    label: tr('حسابي', 'Account'),
                    excludeSemantics: true,
                    onTap: () => onTab(3),
                    child: GestureDetector(
                    onTap: () => onTab(3),
                    child: Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.primary100, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: Text(store.initial, style: AppText.h2.copyWith(color: AppColors.primary700)),
                    ),
                  )),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(DateTime.now().hour < 12 ? tr('صباح الخير،', 'Good morning,') : tr('مساء الخير،', 'Good evening,'), style: AppText.caption),
                      Text(store.displayName, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  CircleIconButton(Icons.search_rounded, label: tr('بحث', 'Search'), onTap: () => onTab(1)),
                  const SizedBox(width: 10),
                  CircleIconButton(Icons.notifications_none_rounded, label: unread == 0 ? tr('الإشعارات', 'Notifications') : tr('الإشعارات، $unread غير مقروءة', 'Notifications, $unread unread'), badge: unread == 0 ? null : unread, onTap: () => Navigator.of(context).pushNamed(Routes.notifications)),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
                  children: [
                    const SyncBanner(),
                    if (store.hasSamples)
                      CalloutCard(
                        icon: Icons.lightbulb_outline_rounded,
                        title: tr('هذي فواتير مثال', 'These are sample invoices'),
                        sub: tr('حطيناها عشان تشوف شكل التطبيق. امسحها وابدأ بفواتيرك.', 'They’re here to show you around. Clear them and start with your own.'),
                        action: tr('ابدأ بفواتيري', 'Start with my invoices'),
                        onAction: () => _startFresh(context),
                      ),
                    const WarrantyHintCard(),
                    const _SummaryCard(),
                    const SizedBox(height: 22),
                    Row(children: [
                      _quick(Icons.qr_code_scanner_rounded, tr('مسح QR', 'Scan QR'), primary: true, onTap: () => startAdd(context, AddMethod.qr)),
                      _quick(Icons.photo_camera_outlined, tr('تصوير', 'Photo'), onTap: () => startAdd(context, AddMethod.photo)),
                      _quick(Icons.upload_file_outlined, tr('رفع صورة', 'Upload'), onTap: () => startAdd(context, AddMethod.upload)),
                      _quick(Icons.edit_note_rounded, tr('إدخال يدوي', 'Enter manually'), onTap: () => startAdd(context, AddMethod.manual)),
                    ]),
                    const SizedBox(height: 13),
                    if (expiring.isNotEmpty) ...[
                      SectionHeader(tr('تنتهي قريبًا', 'Expiring soon'), action: tr('عرض الكل', 'View all'), onAction: () => onTab(1)),
                      const SizedBox(height: 3),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var i = 0; i < expiring.length; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(child: _ExpiringCard(expiring[i], onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: expiring[i].id))),
                        ],
                      ]),
                      const SizedBox(height: 13),
                    ],
                    SectionHeader(tr('آخر الفواتير', 'Recent invoices'), action: recent.isEmpty ? null : tr('عرض الكل', 'View all'), onAction: () => onTab(1)),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: recent.isEmpty
                          ? EmptyState(
                              icon: Icons.receipt_long_outlined,
                              title: tr('ما أضفت أي فاتورة للحين', 'No invoices yet'),
                              sub: tr('امسح رمز QR في فاتورتك وخلها محفوظة هنا', 'Scan the QR code on your invoice to keep it here'),
                              action: tr('إضافة فاتورة', 'Add invoice'),
                              onAction: () => showAddInvoiceSheet(context),
                            )
                          : Column(children: [
                              for (var i = 0; i < recent.length; i++)
                                InvoiceRow(recent[i], last: i == recent.length - 1, onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: recent[i].id)),
                            ]),
                    ),
                  ],
                ),
              ),
            ]),
          );
        },
      );

  Future<void> _startFresh(BuildContext context) async {
    // ما غيّر شي للحين: ضغطة وحدة تكفي. غيّر أو أضاف: نسأله أول
    if (!store.isDemo && !await confirmAction(context, tr('نمسح الفواتير التجريبية؟', 'Clear the sample invoices?'), tr('بتنمسح فواتير المثال وأي تعديل سويته عليها. فواتيرك اللي أضفتها تبقى.', 'The sample invoices and any changes you made to them will be removed. The invoices you added stay.'), tr('امسحها', 'Clear'), danger: true)) return;
    store.removeSamples();
    if (context.mounted) Device.toast(context, tr('جاهز! أضف أول فاتورة لك', 'All set! Add your first invoice'));
  }

  Widget _quick(IconData icon, String label, {bool primary = false, VoidCallback? onTap}) => Expanded(
        child: Semantics(
          container: true,
          button: true,
          child: GestureDetector(
            onTap: onTap,
            child: Column(children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(color: primary ? AppColors.primaryFill : AppColors.surface, borderRadius: BorderRadius.circular(20), boxShadow: primary ? AppShadows.float : AppShadows.card),
                child: Icon(icon, size: 26, color: primary ? Colors.white : AppColors.primary600),
              ),
              const SizedBox(height: 8),
              Text(label, style: AppText.label.copyWith(fontSize: 12)),
            ]),
          ),
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard();
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _build(context)); // const: ما ينرسم مع الشاشة لحاله

  Widget _build(BuildContext context) {
    Widget stat(int n, String l, Color dot) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text.rich(TextSpan(children: [TextSpan(text: '$n', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' $l')]), style: AppText.label.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white)),
        ]);
    Widget sep() => Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 4), color: Colors.white.withValues(alpha: 0.25));
    // يصغر شوي على الجوالات الضيقة بدل ما يطلع برا البطاقة
    Widget fit(Widget w) => Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: w));
    final n = store.underWarranty;
    return Container(
      height: 176,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(26), boxShadow: AppShadows.float),
      child: Stack(children: [
        PositionedDirectional(end: -26, bottom: -28, child: Opacity(opacity: 0.08, child: const ShieldLogo(size: 150, white: true))),
        PositionedDirectional(start: 210, top: -60, child: Container(width: 180, height: 180, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), shape: BoxShape.circle))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.verified_user_rounded, size: 18, color: Colors.white),
              const SizedBox(width: 6),
              Expanded(child: Text(tr('قيمة مشترياتك تحت الضمان', 'Value under warranty'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.9)))),
              const SizedBox(width: 8),
              Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.onGradient, borderRadius: BorderRadius.circular(13)),
                child: Text(n == 1 ? tr('منتج واحد', '1 product') : tr('$n منتج', '$n products'), style: AppText.label.copyWith(color: Colors.white)),
              ),
            ]),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: store.underWarrantyValue),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Money(v, size: 34, color: Colors.white, currencySize: 16),
            ),
            const Spacer(),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: AppColors.onGradient, borderRadius: BorderRadius.circular(14)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                fit(stat(store.count(WarrantyStatus.active), tr('ساري', 'Active'), const Color(0xFF5EE6A0))),
                sep(),
                fit(stat(store.count(WarrantyStatus.expiring), tr('ينتهي قريبًا', 'Expiring soon'), AppColors.gold500)),
                sep(),
                fit(stat(store.count(WarrantyStatus.expired), tr('منتهي', 'Expired'), const Color(0xFFFF8A8E))),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _ExpiringCard extends StatelessWidget {
  const _ExpiringCard(this.p, {this.onTap});
  final Product p;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final left = p.daysLeft;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ProductTile(icon: p.icon, tone: Tone.warning, size: 40),
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(fit: BoxFit.scaleDown, child: StatusBadge(status: WarrantyStatus.expiring, label: left == 0 ? tr('اليوم', 'Today') : daysWord(left))),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text(p.name, style: AppText.title.copyWith(fontSize: 13, height: 20 / 13), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(p.store, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 10),
        ProgressLine(value: (1 - left / p.totalDays).clamp(0.0, 1.0), color: AppColors.warning500, track: AppColors.warning50),
        const SizedBox(height: 6),
        Text(tr('ينتهي ${fmtDateShort(p.ends)}', 'Ends ${fmtDateShort(p.ends)}'), style: AppText.caption.copyWith(fontSize: 11, height: 16 / 11, color: AppColors.textTertiary)),
      ]),
    );
  }
}
