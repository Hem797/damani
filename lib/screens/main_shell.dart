import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/backup.dart';
import '../data/cloud.dart';
import '../data/device.dart';
import '../data/lock.dart';
import '../data/premium.dart';
import '../data/rate_limit.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../data/text_clean.dart';
import '../widgets/ui.dart';
import 'expenses_screen.dart';

/// الهيكل الرئيسي: أربعة أقسام + زر إضافة في المنتصف.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0, this.openAddSheet = false, this.addedProductId});
  final int initialTab;
  final bool openAddSheet;

  /// إذا وصلنا من شاشة «تم الحفظ» نعرض رسالة مع زر لفتح الفاتورة.
  final String? addedProductId;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // نطلب إذن التنبيهات بعد أول فاتورة حقيقية، مو أول ما يفتح التطبيق (إرشادات أبل وقوقل: اطلب الإذن وقت الحاجة)
      if (!store.isDemo && store.products.isNotEmpty) Reminders.requestPermission();
      final fromNotification = Reminders.launchProductId;
      if (fromNotification != null) {
        Reminders.launchProductId = null;
        Navigator.of(context).pushNamed(Routes.details, arguments: fromNotification);
      }
      if (widget.openAddSheet) showAddInvoiceSheet(context);
      checkBankInbox(context);
      final id = widget.addedProductId;
      if (id != null) {
        final reminders = store.byId(id)?.reminders.isNotEmpty ?? false;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF5EE6A0), size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(reminders ? tr('تم حفظ الفاتورة وجدولة التنبيهات', 'Invoice saved and reminders set') : tr('تم حفظ الفاتورة', 'Invoice saved'))),
          ]),
          action: SnackBarAction(label: tr('عرض', 'View'), textColor: const Color(0xFF5EE6A0), onPressed: () => Navigator.of(context).pushNamed(Routes.details, arguments: id)),
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        ));
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: IndexedStack(index: _tab, children: [
          HomeTab(onTab: (i) => setState(() => _tab = i)),
          const InvoicesTab(),
          const StatsTab(),
          const ProfileTab(),
        ]),
        bottomNavigationBar: _BottomNav(current: _tab, onTab: (i) => setState(() => _tab = i), onAdd: () => showAddInvoiceSheet(context)),
      );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.current, required this.onTab, required this.onAdd});
  final int current;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;
  static List<(IconData, IconData, String)> get _items => [
    (Icons.home_outlined, Icons.home_rounded, tr('الرئيسية', 'Home')),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, tr('فواتيري', 'Invoices')),
    (Icons.insights_outlined, Icons.insights_rounded, tr('الإحصائيات', 'Stats')),
    (Icons.person_outline_rounded, Icons.person_rounded, tr('حسابي', 'Profile')),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    Widget tab(int i) {
      final on = i == current;
      final it = _items[i];
      return Expanded(
        child: InkResponse(
          onTap: () => onTab(i),
          radius: 32,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 30,
              decoration: BoxDecoration(color: on ? AppColors.primary100 : Colors.transparent, borderRadius: BorderRadius.circular(15)),
              child: Icon(on ? it.$2 : it.$1, size: 22, color: on ? AppColors.primary700 : AppColors.textTertiary),
            ),
            const SizedBox(height: 3),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(it.$3, style: AppText.label.copyWith(fontSize: 11, height: 14 / 11, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? AppColors.primary700 : AppColors.textTertiary)),
              ),
            ),
          ]),
        ),
      );
    }

    return SizedBox(
      height: 104 + bottom,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Positioned.fill(
          top: 20,
          child: Container(
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(22)), boxShadow: AppShadows.nav),
            padding: EdgeInsets.fromLTRB(8, 6, 8, bottom + 16),
            child: Row(children: [tab(0), tab(1), const SizedBox(width: 64), tab(2), tab(3)]),
          ),
        ),
        Positioned(
          top: 0,
          child: Semantics(
            button: true,
            label: tr('إضافة فاتورة', 'Add invoice'),
            child: GestureDetector(
              onTap: onAdd,
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(gradient: AppColors.buttonGradient, shape: BoxShape.circle, boxShadow: AppShadows.float, border: Border.all(color: Colors.white, width: 4)),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────── طرق إضافة فاتورة ───────────────────────────────

enum AddMethod { qr, photo, upload, manual, email }

/// يبدأ إضافة فاتورة بالطريقة المختارة.
Future<void> startAdd(BuildContext context, AddMethod m) async {
  final nav = Navigator.of(context);
  switch (m) {
    case AddMethod.qr:
      nav.pushNamed(Routes.scan);
    case AddMethod.manual:
      nav.pushNamed(Routes.invoiceForm);
    case AddMethod.email:
      nav.pushNamed(Routes.emailImport);
    case AddMethod.photo:
    case AddMethod.upload:
      final path = await Device.pickImage(m == AddMethod.photo ? ImageSource.camera : ImageSource.gallery);
      if (path == null) return;
      nav.pushNamed(Routes.invoiceForm, arguments: InvoiceDraft(image: path, date: DateTime.now()));
  }
}

Future<void> showAddInvoiceSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C081815),
      builder: (ctx) {
        Widget opt(AddMethod m, IconData icon, String title, String sub, {String? badge, bool primary = false}) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: primary ? AppColors.primary50 : AppColors.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: primary ? AppColors.primary200 : AppColors.border)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    startAdd(context, m);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: primary ? AppColors.primaryFill : AppColors.bg, borderRadius: BorderRadius.circular(15)),
                        child: Icon(icon, size: 26, color: primary ? Colors.white : AppColors.primary600),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text(title, style: AppText.title),
                            if (badge != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: AppColors.gold500, borderRadius: BorderRadius.circular(10)),
                                child: Text(badge, style: AppText.label.copyWith(fontSize: 10, fontWeight: FontWeight.w700, color: const Color(0xFF3B2A06))),
                              ),
                            ],
                          ]),
                          Text(sub, style: AppText.caption),
                        ]),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                    ]),
                  ),
                ),
              ),
            );

        return Container(
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(28)), boxShadow: AppShadows.sheet),
          padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.paddingOf(ctx).bottom),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('إضافة فاتورة جديدة', 'Add a new invoice'), style: AppText.h2),
                  Text(tr('اختر الطريقة المناسبة لك', 'Choose how you’d like to add it'), style: AppText.caption),
                ]),
              ),
              CircleIconButton(Icons.close_rounded, label: tr('إغلاق', 'Close'), size: 44, iconSize: 20, bg: AppColors.bg, bordered: false, onTap: () => Navigator.of(ctx).pop()),
            ]),
            const SizedBox(height: 14),
            opt(AddMethod.qr, Icons.qr_code_scanner_rounded, tr('مسح رمز QR', 'Scan QR code'), tr('تعبئة تلقائية لبيانات الفاتورة الضريبية', 'Fills in your tax invoice details automatically'), badge: tr('الأسرع', 'Fastest'), primary: true),
            opt(AddMethod.photo, Icons.photo_camera_outlined, tr('تصوير الفاتورة', 'Take a photo'), tr('نحفظ نسخة واضحة مع بيانات الفاتورة', 'Keeps a clear copy with the invoice details')),
            opt(AddMethod.upload, Icons.upload_file_outlined, tr('رفع صورة الفاتورة', 'Upload an image'), tr('من المعرض أو لقطة شاشة لفاتورة إلكترونية', 'From your photos, or a screenshot of an e-invoice')),
            opt(AddMethod.manual, Icons.edit_note_rounded, tr('إدخال يدوي', 'Enter manually'), tr('أدخل البيانات بنفسك خلال دقيقة', 'Type in the details in about a minute')),
            if (Premium.canUse(Feature.emailImport)) opt(AddMethod.email, Icons.mark_email_read_outlined, tr('من الإيميل', 'From email'), tr('فواتير نون وأمازون وجرير وإكسترا', 'noon, Amazon, Jarir and eXtra invoices')),
          ])),
        );
      },
    );

/// حالة فارغة لطيفة.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.sub, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? sub, action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Column(children: [
          Container(width: 72, height: 72, decoration: BoxDecoration(color: AppColors.primary50, shape: BoxShape.circle), child: Icon(icon, size: 34, color: AppColors.primary500)),
          const SizedBox(height: 12),
          Text(title, style: AppText.title, textAlign: TextAlign.center),
          if (sub != null) Text(sub!, style: AppText.caption, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 14), AppButton(action!, expand: false, icon: Icons.add_rounded, onPressed: onAction)],
        ]),
      );
}

// ─────────────────────────────── الرئيسية ───────────────────────────────

/// مزامنة يدوية بحد (القاعدة 15): ما يقدر يضغطها كثير ورا بعض.
Future<void> syncNow(BuildContext context) async {
  try {
    Limits.manualSync.hit();
  } on RateLimited catch (e) {
    Device.toast(context, e.message, icon: Icons.hourglass_bottom_rounded);
    return;
  }
  final cloud = Cloud.instance;
  await cloud.pull();
  if (!context.mounted) return;
  final ok = cloud.lastError == null && !cloud.pending;
  Device.toast(context, ok ? tr('كل فواتيرك محفوظة في حسابك', 'All your invoices are saved to your account') : tr('النت ضعيف — بنكمل المحاولة لحالنا', 'Weak connection — we’ll keep trying'), icon: ok ? Icons.cloud_done_rounded : Icons.cloud_off_outlined);
}

/// شريط يطلع بس لما فيه تعديلات ما وصلت للسيرفر (النت انقطع)، ويقول للمستخدم إنها محفوظة على جواله وبترتفع لحالها.
class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Cloud.instance,
        builder: (context, _) {
          final cloud = Cloud.instance;
          if (!cloud.signedIn || cloud.lastError == null || !cloud.pending) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
                decoration: BoxDecoration(color: AppColors.gold500.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.cloud_off_outlined, size: 20, color: AppColors.gold500),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr('النت مقطوع أو ضعيف: تعديلاتك محفوظة على جوالك، وبترتفع لحسابك لحالها', 'You’re offline or the connection is weak. Your changes are saved on this phone and will sync automatically.'), style: AppText.caption.copyWith(color: AppColors.textPrimary))),
                  TextButton(
                    onPressed: cloud.syncing ? null : () => syncNow(context),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                    child: Text(cloud.syncing ? '...' : tr('حاول الحين', 'Try now')),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}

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
  Widget build(BuildContext context) {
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
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(13)),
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
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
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

// ─────────────────────────────── فواتيري ───────────────────────────────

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

// ─────────────────────────────── الإحصائيات ───────────────────────────────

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

// ─────────────────────────────── حسابي ───────────────────────────────

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Future<bool> _confirm(BuildContext context, String title, String body, String action, {bool danger = false}) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(title, style: AppText.h3),
          content: Text(body, style: AppText.body),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء', 'Cancel'))),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(action, style: TextStyle(color: danger ? AppColors.dangerText : AppColors.primary600, fontWeight: FontWeight.w700))),
          ],
        ),
      ) ??
      false;

  /// تأكيد الإيميل: يتحقق لو ضغط الرابط، وإلا يعرض إعادة الإرسال.
  Future<void> _verifyEmail(BuildContext context) async {
    try {
      if (await Cloud.instance.checkVerified()) {
        if (context.mounted) Device.toast(context, tr('تم تأكيد إيميلك', 'Your email is verified'));
        return;
      }
    } catch (e) {
      if (context.mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
      return;
    }
    if (!context.mounted) return;
    final email = Cloud.instance.user?.email ?? '';
    final resend = await _confirm(context, tr('ما تأكد للحين', 'Not verified yet'), tr('افتح الإيميل اللي أرسلناه لـ $email واضغط الرابط اللي فيه، وبعدها ارجع واضغط «أكّد إيميلك». ما لقيته؟ شوف مجلد الرسائل غير المرغوب فيها (Spam).', 'Open the email we sent to $email and tap the link in it, then come back and tap “Verify your email”. Can’t find it? Check your spam folder.'), tr('أرسله مرة ثانية', 'Send again'));
    if (!resend || !context.mounted) return;
    try {
      await Cloud.instance.resendVerification();
      if (context.mounted) Device.toast(context, tr('أرسلنا الرابط مرة ثانية', 'We sent the link again'));
    } catch (e) {
      if (context.mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _editName(BuildContext context) async {
    final c = TextEditingController(text: store.userName == 'ضيف' ? '' : store.userName);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(tr('تعديل الاسم', 'Edit name'), style: AppText.h3),
        content: TextField(controller: c, autofocus: true, maxLength: TextLimits.name, inputFormatters: const [LatinDigitsFormatter()], style: AppText.bodyMedium, decoration: InputDecoration(hintText: tr('اسمك', 'Your name'), counterText: ''), onSubmitted: (v) => Navigator.of(ctx).pop(v)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty) store.setName(v);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([store, Cloud.instance]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final cloud = Cloud.instance;
    Widget stat(String n, String l) => Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(n, style: AppText.h2.copyWith(fontSize: 18, height: 26 / 18)), Text(l, style: AppText.caption)]));
    final reminders = store.products.where((p) => p.reminders.isNotEmpty && p.status != WarrantyStatus.expired).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        SizedBox(
          height: 236 + top,
          child: Stack(children: [
            StatusBar.onDark(child: Container(
              height: 196 + top,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(30))),
              child: Stack(children: [
                PositionedDirectional(end: -60, top: -80, child: Container(width: 220, height: 220, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), shape: BoxShape.circle))),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, top + 22, 20, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 3)),
                      child: Text(store.initial, style: AppText.h1.copyWith(fontSize: 28, color: const Color(0xFF0A6255))), // على أبيض في الوضعين
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(store.displayName, style: AppText.h2.copyWith(fontSize: 19, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (cloud.signedIn)
                          Text(cloud.user?.email ?? '', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)))
                        else
                          Text(cloud.enabled ? tr('بدون حساب — على هذا الجوال', 'No account — on this phone only') : tr('على هذا الجوال', 'On this phone'), style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                      ]),
                    ),
                    CircleIconButton(Icons.edit_outlined, label: tr('تعديل الاسم', 'Edit name'), size: 44, iconSize: 20, bg: Colors.white.withValues(alpha: 0.18), color: Colors.white, bordered: false, onTap: () => _editName(context)),
                  ]),
                ),
              ]),
            )),
            PositionedDirectional(
              start: 20,
              end: 20,
              top: 150 + top,
              child: Container(
                height: 80,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), boxShadow: AppShadows.card),
                child: Row(children: [
                  stat('${store.products.length}', tr('فاتورة', 'Invoices')),
                  Container(width: 1, height: 34, color: AppColors.divider),
                  stat('${store.underWarranty}', tr('ضمان ساري', 'Active warranties')),
                  Container(width: 1, height: 34, color: AppColors.divider),
                  stat('${store.openClaims}', tr('طلب صيانة', 'Repair requests')),
                ]),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(children: [
            _group(tr('البيانات والأمان', 'Data & security'), [
              if (cloud.signedIn && !cloud.emailVerified)
                _tile(Icons.mark_email_unread_outlined, tr('أكّد إيميلك', 'Verify your email'), tone: Tone.warning, sub: tr('اضغط الرابط اللي وصلك على إيميلك، وبعدها اضغط هنا', 'Tap the link we emailed you, then tap here'), onTap: () => _verifyEmail(context)),
              if (cloud.signedIn)
                _tile(cloud.lastError != null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined, tr('الحفظ السحابي', 'Cloud backup'),
                    sub: cloud.syncing
                        ? tr('جاري المزامنة...', 'Syncing...')
                        : cloud.lastError != null || cloud.pending
                            ? tr('فيه تعديلات ما ارتفعت — اضغط للمحاولة', 'Some changes haven’t synced — tap to retry')
                            : cloud.lastSync != null
                                ? tr('آخر مزامنة ${fmtTime(cloud.lastSync!)} · ${store.products.length} فاتورة', 'Last synced ${fmtTime(cloud.lastSync!)} · ${nEn(store.products.length, 'invoice')}')
                                : tr('${store.products.length} فاتورة', nEn(store.products.length, 'invoice')),
                    onTap: cloud.syncing ? null : () => syncNow(context)),
              if (cloud.signedIn && cloud.imagesEnabled)
                _tile(cloud.imagesUnavailable ? Icons.hide_image_outlined : Icons.photo_library_outlined, tr('نسخة الصور', 'Photo backup'),
                    sub: !cloud.emailVerified
                        ? tr('تشتغل بعد ما تأكّد إيميلك — صورك محفوظة على جوالك', 'Starts once you verify your email — your photos are saved on this phone')
                        : cloud.imagesUnavailable
                        ? tr('غير مفعّلة بعد — صورك محفوظة على جوالك', 'Not available yet — your photos are saved on this phone')
                        : cloud.imagesPending > 0
                            ? tr('${cloud.imagesPending} صورة بانتظار الرفع', '${nEn(cloud.imagesPending, 'photo')} waiting to upload')
                            : cloud.imagesBackedUp == 0
                                ? tr('صور فواتيرك ترتفع لحسابك تلقائيًا', 'Your invoice photos upload to your account automatically')
                                : tr('${cloud.imagesBackedUp} صورة محفوظة في حسابك', '${nEn(cloud.imagesBackedUp, 'photo')} saved to your account'),
                    onTap: () => cloud.syncImages()),
              if (!cloud.signedIn && cloud.enabled)
                _tile(Icons.cloud_upload_outlined, tr('احفظ فواتيرك في السحابة', 'Back up your invoices'), sub: tr('سجّل بإيميلك وترجع فواتيرك لو غيّرت جوالك', 'Sign up with your email to get your invoices back if you change phones'), onTap: () => Navigator.of(context).pushNamed(Routes.login))
              else if (!cloud.signedIn)
                _tile(Icons.phone_android_rounded, tr('بياناتك محفوظة على جوالك', 'Your data is saved on this phone'), sub: tr('${store.products.length} فاتورة · تُحفظ تلقائيًا', '${nEn(store.products.length, 'invoice')} · saved automatically')),
              _tile(Icons.fingerprint_rounded, tr('قفل التطبيق بالبصمة', 'Biometric app lock'), sub: tr('يُطلب عند فتح التطبيق', 'Asked for when you open the app'), toggle: store.biometric, onToggle: (v) async {
                if (!await AppLock.available()) {
                  if (context.mounted) Device.toast(context, tr('جهازك ما يدعم القفل بالبصمة', 'This phone doesn’t support biometric lock'), icon: Icons.error_outline_rounded);
                  return;
                }
                if (await AppLock.authenticate(v ? tr('تأكيد تفعيل القفل', 'Confirm turning on the app lock') : tr('تأكيد إيقاف القفل', 'Confirm turning off the app lock'))) store.setBiometric(v);
              }),
              _tile(Icons.backup_outlined, tr('حفظ نسخة احتياطية', 'Save a backup'), sub: tr('فواتيرك ومصاريفك وصورها في ملف واحد', 'Your invoices, expenses and photos in one file'), onTap: () async {
                if (!await _confirm(context, tr('حفظ نسخة احتياطية؟', 'Save a backup?'), tr('الملف فيه كل فواتيرك ومصاريفك وصورها، وأي أحد يوصل له يقدر يقراه. احفظه في مكان خاص فيك، ولا ترسله لأحد.', 'The file contains all your invoices, expenses and photos, and anyone who gets it can read it. Keep it somewhere private and don’t send it to anyone.'), tr('حفظ', 'Save'))) return;
                final ok = await Backup.export();
                if (!ok && context.mounted) Device.toast(context, tr('ما قدرنا نجهز النسخة، حاول مرة ثانية', 'We couldn’t create the backup. Please try again.'), icon: Icons.error_outline_rounded);
              }),
              _tile(Icons.settings_backup_restore_rounded, tr('استرجاع نسخة احتياطية', 'Restore a backup'), last: store.ownerUid != null, onTap: () async {
                if (!await _confirm(context, tr('استرجاع نسخة احتياطية؟', 'Restore a backup?'), cloud.signedIn ? tr('بنستبدل فواتيرك ومصاريفك الحالية (هنا وفي حسابك) باللي في الملف.', 'Your current invoices and expenses (here and in your account) will be replaced with the ones in the file.') : tr('بنستبدل فواتيرك ومصاريفك الحالية باللي في الملف.', 'Your current invoices and expenses will be replaced with the ones in the file.'), tr('اختيار الملف', 'Choose file'))) return;
                try {
                  final n = await Backup.import();
                  if (n != null && context.mounted) Device.toast(context, tr('تم استرجاع ${n == 1 ? tr('فاتورة واحدة', '1 invoice') : '$n فاتورة'}', '${nEn(n, 'invoice')} restored'));
                } on BackupError catch (e) {
                  if (context.mounted) Device.toast(context, e.message, icon: Icons.error_outline_rounded);
                }
              }),
              // لمن بدون حساب بس: مع حساب كانت تحذف فواتيره الحقيقية من السحابة
              if (store.ownerUid == null)
                _tile(Icons.restart_alt_rounded, tr('استرجاع البيانات التجريبية', 'Restore sample data'), tone: Tone.gold, last: true, onTap: () async {
                  if (await _confirm(context, tr('استرجاع البيانات التجريبية؟', 'Restore sample data?'), tr('بنستبدل فواتيرك الحالية بالفواتير التجريبية.', 'Your current invoices will be replaced with sample invoices.'), tr('استرجاع', 'Restore'), danger: true)) store.resetDemo();
                }),
            ]),
            _group(tr('التفضيلات', 'Preferences'), [
              _tile(Icons.notifications_none_rounded, tr('التنبيهات', 'Reminders'), tone: Tone.gold, sub: Reminders.supported ? tr('تذكير قبل انتهاء الضمان ومهلة الاسترجاع', 'Before a warranty or return period ends') : null, value: reminders == 1 ? tr('منتج واحد', '1 product') : tr('$reminders منتج', '$reminders products'), onTap: () {
                Reminders.requestPermission();
                Navigator.of(context).pushNamed(Routes.notifications);
              }),
              if (Reminders.supported)
                _tile(Icons.notifications_active_outlined, tr('جرّب التنبيه', 'Test a reminder'), tone: Tone.gold, sub: tr('يوصلك إشعار بعد 10 ثواني — اطلع من التطبيق أو اقفل الجوال', 'You’ll get a notification in 10 seconds — leave the app or lock your phone'), onTap: () async {
                  try {
                    Limits.testNotice.hit();
                  } on RateLimited catch (e) {
                    Device.toast(context, e.message, icon: Icons.timer_outlined);
                    return;
                  }
                  final ok = await Reminders.sendTest(store.products);
                  if (!context.mounted) return;
                  Device.toast(context, ok ? tr('بيوصلك الإشعار بعد 10 ثواني', 'You’ll get the notification in 10 seconds') : tr('فعّل الإشعارات لضماني من الإعدادات', 'Turn on notifications for Damani in Settings'), icon: ok ? Icons.notifications_active_outlined : Icons.error_outline_rounded);
                }),
              _tile(Icons.dark_mode_outlined, tr('المظهر', 'Appearance'), tone: Tone.indigo, value: _themeLabels[store.themeMode], onTap: () => _pickTheme(context)),
              _tile(Icons.language_rounded, tr('اللغة', 'Language'), tone: Tone.sky, value: tr('العربية', 'English'), last: true, onTap: () => _pickLanguage(context)),
            ]),
            _group(tr('المساعدة', 'Help'), [
              _tile(Icons.support_agent_rounded, tr('تواصل معنا', 'Contact us'), onTap: Device.support),
              _tile(Icons.info_outline_rounded, tr('عن ضماني', 'About Damani'), value: tr('الإصدار 1.0', 'Version 1.0'), onTap: () => showAboutDialog(
                    context: context,
                    applicationName: tr('ضماني', 'Damani'),
                    applicationVersion: '1.0.0',
                    applicationIcon: const ShieldLogo(size: 44),
                    children: [Text(tr('لا فاتورة تضيع، ولا ضمان يفوتك.\n\nمشروع طلابي — جامعة القصيم، الكلية التطبيقية بعنيزة.\nإبراهيم نعيم العبودي · علي إبراهيم العدل\nإشراف: د. عبدالعزيز البقمي', 'Never lose an invoice. Never miss a warranty.\n\nA student project — Qassim University, Applied College in Unaizah.\nIbrahim Naeem Alaboudi · Ali Ibrahim Aladl\nSupervised by Dr. Abdulaziz Albaqami'), style: AppText.caption.copyWith(height: 1.7))],
                  )),
              _tile(Icons.delete_outline_rounded, tr('حذف كل الفواتير', 'Delete all invoices'), danger: true, onTap: () async {
                if (await _confirm(context, tr('حذف كل الفواتير؟', 'Delete all invoices?'), cloud.signedIn ? tr('بتنحذف كل الفواتير وطلبات الضمان والمصاريف من جوالك ومن حسابك في السحابة، وما تقدر ترجعها.', 'All invoices, warranty requests and expenses will be deleted from this phone and from your cloud account. This can’t be undone.') : tr('بتنحذف كل الفواتير وطلبات الضمان والمصاريف من جهازك، وما تقدر ترجعها.', 'All invoices, warranty requests and expenses will be deleted from this phone. This can’t be undone.'), tr('حذف', 'Delete'), danger: true)) store.clearAll();
              }),
              if (cloud.signedIn)
                _tile(Icons.person_remove_outlined, tr('حذف الحساب', 'Delete account'), danger: true, onTap: () => _deleteAccount(context)),
              _tile(Icons.logout_rounded, tr('تسجيل الخروج', 'Sign out'), danger: true, last: true, onTap: () async {
                // بيانات حساب (حتى لو جلسته انتهت لحالها): تنمسح من الجوال، وإلا يشوفها اللي يدخل بعده «بدون حساب»
                if (cloud.signedIn || store.ownerUid != null) {
                  if (!await _confirm(context, tr('تسجيل الخروج؟', 'Sign out?'), tr('فواتيرك محفوظة في حسابك وبتنمسح من هذا الجوال، وترجع لما تسجّل دخول. الصور ما تنحفظ في السحابة، فاحفظ نسخة احتياطية إذا تبيها.', 'Your invoices are saved to your account. They’ll be removed from this phone and come back when you sign in. Photos aren’t stored in the cloud, so save a backup first if you want to keep them.'), tr('خروج', 'Sign out'), danger: true)) return;
                  if (!context.mounted) return;
                  // لو فيه تعديل ما وصل للحساب (النت مقطوع) نقول له قبل ما يضيع
                  if (cloud.unsaved) await _wait(context, tr('نحفظ آخر تعديلاتك في حسابك...', 'Saving your latest changes to your account...'), cloud.flush);
                  if (cloud.unsaved) {
                    if (!context.mounted || !await _confirm(context, tr('فيه تعديلات ما وصلت لحسابك', 'Some changes haven’t reached your account'), tr('لو طلعت الحين بتضيع آخر تعديلاتك وما ترجع. الأحسن تنتظر لين يرجع النت، أو تحفظ نسخة احتياطية.', 'If you sign out now, you’ll lose your latest changes for good. It’s better to wait until you’re back online, or save a backup.'), tr('اطلع وضيّعها', 'Sign out anyway'), danger: true)) return;
                  }
                  await cloud.signOut(force: true);
                  await store.wipeDevice();
                }
                store.logout();
                if (context.mounted) Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
              }),
            ]),
          ]),
        ),
      ],
    );
  }

  /// يغطي الشاشة لين يخلص [job]، عشان ما ينضغط شي وإحنا نحذف أو نطلع.
  Future<void> _wait(BuildContext context, String text, Future<void> Function() job) async {
    final nav = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.surface,
          content: Row(children: [const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)), const SizedBox(width: 16), Expanded(child: Text(text, style: AppText.body))]),
        ),
      ),
    );
    unawaited(nav.push(route));
    try {
      await job();
    } finally {
      if (route.isActive) nav.removeRoute(route);
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final c = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(tr('حذف الحساب نهائيًا؟', 'Delete account permanently?'), style: AppText.h3),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('بنحذف حسابك وكل فواتيرك من السحابة ومن هذا الجوال، وما تقدر ترجعها. اكتب كلمة المرور للتأكيد:', 'Your account and all your invoices will be deleted from the cloud and from this phone. This can’t be undone. Enter your password to confirm:'), style: AppText.body.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(controller: c, obscureText: true, autofocus: true, autocorrect: false, enableSuggestions: false, textDirection: TextDirection.ltr, decoration: InputDecoration(hintText: tr('كلمة المرور', 'Password'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء', 'Cancel'), style: AppText.title.copyWith(color: AppColors.textSecondary))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr('حذف الحساب', 'Delete account'), style: AppText.title.copyWith(color: AppColors.danger500))),
        ],
      ),
    );
    if (password == null || password.isEmpty || !context.mounted) return;
    try {
      await _wait(context, tr('نحذف حسابك وبياناتك...', 'Deleting your account and data...'), () async {
        await Cloud.instance.deleteAccount(password);
        await store.wipeDevice();
      });
      store.logout();
      if (context.mounted) Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
    } catch (e) {
      if (context.mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
    }
  }

  static Map<String, String> get _themeLabels => {'system': tr('حسب الجوال', 'Same as phone'), 'light': tr('فاتح', 'Light'), 'dark': tr('داكن', 'Dark')};

  Future<void> _pickTheme(BuildContext context) async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 12),
            Text(tr('المظهر', 'Appearance'), style: AppText.h3),
            const SizedBox(height: 8),
            for (final (key, icon) in const [('system', Icons.brightness_auto_rounded), ('light', Icons.light_mode_outlined), ('dark', Icons.dark_mode_outlined)])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon, color: AppColors.primary600),
                title: Text(_themeLabels[key]!, style: AppText.bodyMedium),
                trailing: store.themeMode == key ? Icon(Icons.check_circle_rounded, color: AppColors.primary600) : null,
                onTap: () => Navigator.of(ctx).pop(key),
              ),
          ]),
        ),
      ),
    );
    if (mode != null) store.setThemeMode(mode);
  }

  /// كل لغة مكتوبة باسمها، عشان اللي دخل اللغة الغلط يعرف يرجع.
  Future<void> _pickLanguage(BuildContext context) async {
    final code = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 12),
            Text(tr('اللغة', 'Language'), style: AppText.h3),
            const SizedBox(height: 8),
            for (final (key, name) in const [('ar', 'العربية'), ('en', 'English')])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(name, style: AppText.bodyMedium),
                trailing: store.language == key ? Icon(Icons.check_circle_rounded, color: AppColors.primary600) : null,
                onTap: () => Navigator.of(ctx).pop(key),
              ),
          ]),
        ),
      ),
    );
    if (code != null && code != store.language) store.setLanguage(code);
  }

  Widget _group(String title, List<Widget> kids) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8), child: Text(title, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w700))),
          AppCard(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2), child: Column(children: kids)),
        ]),
      );

  Widget _tile(IconData icon, String title, {Tone tone = Tone.primary, String? sub, String? value, bool? toggle, ValueChanged<bool>? onToggle, bool danger = false, bool last = false, VoidCallback? onTap}) {
    final t = danger ? Tone.danger : tone;
    return Semantics(
      container: true,
      toggled: toggle,
      child: InkWell(
      onTap: onTap ?? (toggle != null ? () => onToggle?.call(!toggle) : null),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 20, color: t.fg)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600, color: danger ? AppColors.dangerText : AppColors.textPrimary)),
                if (sub != null) Text(sub, style: AppText.caption),
              ]),
            ),
            if (value != null) ...[Text(value, style: AppText.caption), const SizedBox(width: 4)],
            if (toggle != null)
              ToggleShape(toggle)
            else if (!danger && onTap != null)
              Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
          ]),
        ),
        if (!last) Divider(height: 1, indent: 50, color: AppColors.divider),
      ]),
    ));
  }
}

/// بطاقة «المصاريف اليومية» في الإحصائيات: مجموع الشهر من رسائل البنك.
class ExpensesEntryCard extends StatelessWidget {
  const ExpensesEntryCard({super.key});

  @override
  Widget build(BuildContext context) {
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
