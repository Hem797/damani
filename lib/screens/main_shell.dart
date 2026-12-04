import 'package:flutter/material.dart';

import '../data/demo_data.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// الهيكل الرئيسي: أربعة أقسام + زر إضافة في المنتصف.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0, this.openAddSheet = false, this.showAddedSnack = false});
  final int initialTab;
  final bool openAddSheet;
  final bool showAddedSnack;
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
      if (widget.openAddSheet) showAddInvoiceSheet(context);
      if (widget.showAddedSnack) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Row(children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF5EE6A0), size: 22),
            SizedBox(width: 10),
            Expanded(child: Text('تم حفظ الفاتورة وجدولة التنبيهات')),
          ]),
          action: SnackBarAction(label: 'عرض', textColor: const Color(0xFF5EE6A0), onPressed: () => Navigator.of(context).pushNamed(Routes.detailsNew)),
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        ));
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: IndexedStack(index: _tab, children: [
          HomeTab(onTab: (i) => setState(() => _tab = i), justAdded: widget.showAddedSnack),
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
  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'فواتيري'),
    (Icons.insights_outlined, Icons.insights_rounded, 'الإحصائيات'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'),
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
            Text(it.$3, style: AppText.label.copyWith(fontSize: 11, height: 14 / 11, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? AppColors.primary700 : AppColors.textTertiary)),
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
            decoration: const BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(22)), boxShadow: AppShadows.nav),
            padding: EdgeInsets.fromLTRB(8, 6, 8, bottom + 16),
            child: Row(children: [tab(0), tab(1), const SizedBox(width: 64), tab(2), tab(3)]),
          ),
        ),
        Positioned(
          top: 0,
          child: GestureDetector(
            onTap: onAdd,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                gradient: AppColors.buttonGradient,
                shape: BoxShape.circle,
                boxShadow: AppShadows.float,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
            ),
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────── قائمة إضافة فاتورة ───────────────────────────────

Future<void> showAddInvoiceSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C081815),
      builder: (ctx) {
        void go() {
          Navigator.of(ctx).pop();
          Navigator.of(context).pushNamed(Routes.scan);
        }

        Widget opt(IconData icon, String title, String sub, {String? badge, bool primary = false}) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: primary ? AppColors.primary50 : AppColors.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: primary ? AppColors.primary200 : AppColors.border)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: go,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: primary ? AppColors.primary600 : AppColors.bg, borderRadius: BorderRadius.circular(15)),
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
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                    ]),
                  ),
                ),
              ),
            );

        return Container(
          decoration: const BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(28)), boxShadow: AppShadows.sheet),
          padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.paddingOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('إضافة فاتورة جديدة', style: AppText.h2),
                  Text('اختر الطريقة المناسبة لك', style: AppText.caption),
                ]),
              ),
              CircleIconButton(Icons.close_rounded, size: 38, iconSize: 20, bg: AppColors.bg, bordered: false, onTap: () => Navigator.of(ctx).pop()),
            ]),
            const SizedBox(height: 14),
            opt(Icons.qr_code_scanner_rounded, 'مسح رمز QR', 'تعبئة تلقائية لبيانات الفاتورة الضريبية', badge: 'الأسرع', primary: true),
            opt(Icons.photo_camera_outlined, 'تصوير الفاتورة', 'نحفظ نسخة واضحة ونقرأ المبلغ والتاريخ'),
            opt(Icons.upload_file_outlined, 'رفع ملف PDF أو صورة', 'فواتير المتاجر الإلكترونية والبريد'),
            opt(Icons.edit_note_rounded, 'إدخال يدوي', 'أدخل البيانات بنفسك خلال دقيقة'),
          ]),
        );
      },
    );

// ─────────────────────────────── الرئيسية ───────────────────────────────

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onTab, this.justAdded = false});
  final ValueChanged<int> onTab;
  final bool justAdded;

  @override
  Widget build(BuildContext context) {
    final recent = [if (justAdded) DemoData.monitor, ...DemoData.recent];
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primary100, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              child: Text('ع', style: AppText.h2.copyWith(color: AppColors.primary700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مساء الخير،', style: AppText.caption),
                Text(DemoData.userName, style: AppText.h3),
              ]),
            ),
            CircleIconButton(Icons.search_rounded, onTap: () => onTab(1)),
            const SizedBox(width: 10),
            CircleIconButton(Icons.notifications_none_rounded, badge: 3, onTap: () => Navigator.of(context).pushNamed(Routes.notifications)),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
            children: [
              const _SummaryCard(),
              const SizedBox(height: 22),
              Row(children: [
                _quick(context, Icons.qr_code_scanner_rounded, 'مسح QR', primary: true, onTap: () => Navigator.of(context).pushNamed(Routes.scan)),
                _quick(context, Icons.photo_camera_outlined, 'تصوير', onTap: () => Navigator.of(context).pushNamed(Routes.scan)),
                _quick(context, Icons.upload_file_outlined, 'رفع ملف', onTap: () => showAddInvoiceSheet(context)),
                _quick(context, Icons.edit_note_rounded, 'إدخال يدوي', onTap: () => showAddInvoiceSheet(context)),
              ]),
              const SizedBox(height: 22),
              SectionHeader('تنتهي قريبًا', action: 'عرض الكل', onAction: () => onTab(1)),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _ExpiringCard(DemoData.washer, onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: DemoData.washer))),
                const SizedBox(width: 12),
                Expanded(child: _ExpiringCard(DemoData.ac, onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: DemoData.ac))),
              ]),
              const SizedBox(height: 22),
              SectionHeader('آخر الفواتير', action: 'عرض الكل', onAction: () => onTab(1)),
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < recent.length; i++)
                    InvoiceRow(
                      recent[i],
                      last: i == recent.length - 1,
                      onTap: () => recent[i].id == 'monitor'
                          ? Navigator.of(context).pushNamed(Routes.detailsNew)
                          : Navigator.of(context).pushNamed(Routes.details, arguments: recent[i]),
                    ),
                ]),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _quick(BuildContext context, IconData icon, String label, {bool primary = false, VoidCallback? onTap}) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Column(children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(color: primary ? AppColors.primary600 : AppColors.surface, borderRadius: BorderRadius.circular(20), boxShadow: primary ? AppShadows.float : AppShadows.card),
              child: Icon(icon, size: 26, color: primary ? Colors.white : AppColors.primary600),
            ),
            const SizedBox(height: 8),
            Text(label, style: AppText.label.copyWith(fontSize: 12)),
          ]),
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard();
  @override
  Widget build(BuildContext context) {
    Widget stat(String n, String l, Color dot) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text.rich(TextSpan(children: [TextSpan(text: n, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' $l')]), style: AppText.label.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white)),
        ]);
    Widget sep() => Container(width: 1, height: 18, color: Colors.white.withValues(alpha: 0.25));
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
              Text('قيمة مشترياتك تحت الضمان', style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.9))),
              const Spacer(),
              Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(13)),
                child: Text('14 منتج', style: AppText.label.copyWith(color: Colors.white)),
              ),
            ]),
            const Money(18345, size: 34, color: Colors.white, currencySize: 16),
            const Spacer(),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                stat('11', 'ساري', const Color(0xFF5EE6A0)),
                sep(),
                stat('2', 'ينتهي قريبًا', AppColors.gold500),
                sep(),
                stat('1', 'منتهي', const Color(0xFFFF8A8E)),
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
    final left = p.daysLeft ?? 0;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ProductTile(icon: p.icon, tone: Tone.warning, size: 40),
          const Spacer(),
          StatusBadge(status: WarrantyStatus.expiring, label: '$left ${left > 10 ? 'يومًا' : 'أيام'}'),
        ]),
        const SizedBox(height: 10),
        Text(p.name, style: AppText.title.copyWith(fontSize: 13, height: 20 / 13), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(p.store, style: AppText.caption),
        const SizedBox(height: 10),
        ProgressLine(value: left < 10 ? 0.97 : 0.93, color: AppColors.warning500, track: AppColors.warning50),
        const SizedBox(height: 6),
        Text('ينتهي ${p.ends?.replaceAll(' 2026', '') ?? ''}', style: AppText.caption.copyWith(fontSize: 11, height: 16 / 11, color: AppColors.textTertiary)),
      ]),
    );
  }
}

// ─────────────────────────────── فواتيري ───────────────────────────────

class InvoicesTab extends StatefulWidget {
  const InvoicesTab({super.key});
  @override
  State<InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends State<InvoicesTab> {
  int _filter = 0; // 0 الكل · 1 ساري · 2 قريب · 3 منتهي
  String _q = '';

  bool _match(Product p) {
    final okFilter = switch (_filter) {
      1 => p.status == WarrantyStatus.active,
      2 => p.status == WarrantyStatus.expiring,
      3 => p.status == WarrantyStatus.expired,
      _ => true,
    };
    return okFilter && (_q.isEmpty || p.name.contains(_q) || p.store.contains(_q));
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Product>>{};
    for (final p in DemoData.all.where(_match)) {
      groups.putIfAbsent(p.month ?? '', () => []).add(p);
    }
    const totals = {'نوفمبر 2026': 4248.0, 'أكتوبر 2026': 2050.0};
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('فواتيري', style: AppText.h1),
                Text('17 فاتورة · 14 منتج تحت الضمان', style: AppText.caption),
              ]),
            ),
            const CircleIconButton(Icons.swap_vert_rounded),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: Column(children: [
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
              child: Row(children: [
                const Icon(Icons.search_rounded, color: AppColors.textTertiary),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v.trim()),
                    style: AppText.body,
                    decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'ابحث باسم المنتج أو المتجر', hintStyle: AppText.body.copyWith(color: AppColors.textTertiary)),
                  ),
                ),
                Container(width: 1, height: 22, color: AppColors.border),
                const SizedBox(width: 10),
                const Icon(Icons.tune_rounded, color: AppColors.primary600),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              for (final (i, l, c) in const [(0, 'الكل', 17), (1, 'ساري', 11), (2, 'قريب', 2), (3, 'منتهي', 1)]) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: SelectChip(l, count: c, selected: _filter == i, expand: true, onTap: () => setState(() => _filter = i))),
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
                    Expanded(child: Text('منتجان ينتهي ضمانهما خلال أقل من 3 أسابيع', style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: const Color(0xFF9A5B05)))),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
              if (groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Column(children: [
                    const Icon(Icons.receipt_long_outlined, size: 56, color: AppColors.primary200),
                    const SizedBox(height: 10),
                    Text('ما فيه فواتير تطابق البحث', style: AppText.title.copyWith(color: AppColors.textSecondary)),
                  ]),
                ),
              for (final e in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
                  child: Row(children: [
                    Text(e.key == 'attention' ? 'يحتاج انتباهك' : e.key, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    if (totals[e.key] != null) Money(totals[e.key]!, size: 12, weight: FontWeight.w600, color: AppColors.textSecondary, currencySize: 10),
                  ]),
                ),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < e.value.length; i++)
                      InvoiceRow(e.value[i], last: i == e.value.length - 1, onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: e.value[i])),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────── الإحصائيات ───────────────────────────────

class StatsTab extends StatefulWidget {
  const StatsTab({super.key});
  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  bool _yearly = true;

  @override
  Widget build(BuildContext context) {
    const maxV = 5400.0, chartH = 118.0;
    final months = DemoData.months;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الإحصائيات', style: AppText.h1),
                Text('ملخص مشترياتك وضماناتك', style: AppText.caption),
              ]),
            ),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)),
              child: Row(children: [Text('2026', style: AppText.title.copyWith(fontSize: 13)), const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textSecondary)]),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 130),
            children: [
              Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
                child: Row(children: [
                  for (final (i, l) in const [(0, 'شهري'), (1, 'سنوي')])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _yearly = i == 1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: (i == 1) == _yearly ? AppColors.primary600 : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                          child: Text(l, style: AppText.captionMedium.copyWith(fontSize: 13, fontWeight: (i == 1) == _yearly ? FontWeight.w700 : FontWeight.w500, color: (i == 1) == _yearly ? Colors.white : AppColors.textSecondary)),
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_yearly ? 'إجمالي المشتريات في 2026' : 'مشتريات نوفمبر 2026', style: AppText.caption),
                        Money(_yearly ? DemoData.yearTotal : 5397, size: 28, currencySize: 13),
                      ]),
                    ),
                    Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(color: AppColors.success50, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        const Icon(Icons.trending_up_rounded, size: 16, color: AppColors.success500),
                        const SizedBox(width: 2),
                        Text(_yearly ? '12% عن 2025' : '18% عن أكتوبر', style: AppText.label.copyWith(fontWeight: FontWeight.w700, color: AppColors.success500)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: chartH + 22,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (var i = 0; i < months.length; i++)
                        Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: months[i].$2 / maxV * chartH),
                              duration: Duration(milliseconds: 500 + i * 40),
                              curve: Curves.easeOutCubic,
                              builder: (_, h, __) => Container(
                                width: 16,
                                height: h < 8 ? 8 : h,
                                decoration: BoxDecoration(
                                  gradient: i == months.length - 1 ? AppColors.buttonGradient : null,
                                  color: i == months.length - 1 ? null : AppColors.primary100,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(months[i].$1, style: AppText.label.copyWith(fontSize: 9, height: 12 / 9, fontWeight: i == months.length - 1 ? FontWeight.w700 : FontWeight.w500, color: i == months.length - 1 ? AppColors.primary700 : AppColors.textTertiary)),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: _kpi(Icons.account_balance_outlined, 'الضريبة المدفوعة', const Money(DemoData.vatPaid, size: 16, color: Color(0xFF5C3D00)), AppColors.gold100, AppColors.gold700)),
                    const SizedBox(width: 8),
                    Expanded(child: _kpi(Icons.receipt_long_outlined, 'عدد الفواتير', Text('17 فاتورة', style: AppText.title.copyWith(fontSize: 16, color: AppColors.primary800)), AppColors.primary50, AppColors.primary700)),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(children: [
                  Row(children: [Text('حسب الفئة', style: AppText.title), const Spacer(), Text('2026', style: AppText.caption.copyWith(color: AppColors.textTertiary))]),
                  const SizedBox(height: 12),
                  Row(children: [
                    SizedBox(
                      width: 128,
                      height: 128,
                      child: Stack(alignment: Alignment.center, children: [
                        Positioned.fill(child: CustomPaint(painter: DonutPainter([for (final c in DemoData.categories) (c.$2, c.$3)]))),
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('4 فئات', style: AppText.label.copyWith(fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
                          Text('46%', style: AppText.h2.copyWith(fontSize: 22, height: 1.25)),
                          Text('إلكترونيات', style: AppText.label.copyWith(fontSize: 10, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
                        ]),
                      ]),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(children: [
                        for (final c in DemoData.categories)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: c.$3, borderRadius: BorderRadius.circular(3))),
                              const SizedBox(width: 8),
                              Expanded(child: Text(c.$1, style: AppText.captionMedium.copyWith(color: AppColors.textPrimary))),
                              Text('${(c.$2 * 100).round()}%', style: AppText.label.copyWith(fontSize: 12, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                      ]),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 2),
                    child: Row(children: [Text('أكثر المتاجر', style: AppText.title), const Spacer(), Text('عرض الكل', style: AppText.captionMedium.copyWith(color: AppColors.primary600))]),
                  ),
                  _store('عالم التقنية', 10240, 0.82, Tone.primary, Icons.devices_outlined),
                  _store('بيت الأجهزة', 6120, 0.5, Tone.gold, Icons.kitchen_outlined),
                  _store('ركن الأثاث', 2045, 0.18, Tone.indigo, Icons.chair_outlined),
                ]),
              ),
              const SizedBox(height: 14),
              AppButton('تصدير التقرير PDF', kind: ButtonKind.outline, icon: Icons.picture_as_pdf_outlined, onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('جارِ تجهيز التقرير الشهري…'), margin: EdgeInsets.fromLTRB(20, 0, 20, 110)));
              }),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _kpi(IconData icon, String label, Widget value, Color bg, Color fg) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, size: 16, color: fg), const SizedBox(width: 6), Text(label, style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: fg))]),
          const SizedBox(height: 2),
          value,
        ]),
      );

  Widget _store(String name, double v, double pct, Tone tone, IconData icon) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(children: [
          Row(children: [
            ProductTile(icon: icon, tone: tone, size: 36, radius: 11),
            const SizedBox(width: 10),
            Expanded(child: Text(name, style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600))),
            Money(v, size: 13),
          ]),
          const SizedBox(height: 8),
          ProgressLine(value: pct, color: tone.fg, height: 5),
        ]),
      );
}

// ─────────────────────────────── حسابي ───────────────────────────────

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _biometric = true;
  bool _dark = false;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    Widget stat(String n, String l) => Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(n, style: AppText.h2.copyWith(fontSize: 18, height: 26 / 18)), Text(l, style: AppText.caption)]));
    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        SizedBox(
          height: 236 + top,
          child: Stack(children: [
            Container(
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
                      child: Text('ع', style: AppText.h1.copyWith(fontSize: 28, color: AppColors.primary700)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(DemoData.userName, style: AppText.h2.copyWith(fontSize: 19, color: Colors.white)),
                        PhoneText(DemoData.userPhone, style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
                      ]),
                    ),
                    CircleIconButton(Icons.edit_outlined, size: 40, iconSize: 20, bg: Colors.white.withValues(alpha: 0.18), color: Colors.white, bordered: false),
                  ]),
                ),
              ]),
            ),
            PositionedDirectional(
              start: 20,
              end: 20,
              top: 150 + top,
              child: Container(
                height: 80,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), boxShadow: AppShadows.card),
                child: Row(children: [
                  stat('17', 'فاتورة'),
                  Container(width: 1, height: 34, color: AppColors.divider),
                  stat('11', 'ضمان ساري'),
                  Container(width: 1, height: 34, color: AppColors.divider),
                  stat('1', 'طلب صيانة'),
                ]),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(children: [
            _group('العائلة والمشاركة', [_tile(Icons.family_restroom_rounded, 'المشاركة العائلية', tone: Tone.coral, value: '3 أفراد', last: true)]),
            _group('البيانات والأمان', [
              _tile(Icons.cloud_done_outlined, 'النسخ الاحتياطي', sub: 'آخر نسخة: اليوم 9:12 ص'),
              _tile(Icons.fingerprint_rounded, 'قفل التطبيق بالبصمة', toggle: _biometric, onToggle: (v) => setState(() => _biometric = v)),
              _tile(Icons.download_outlined, 'تصدير البيانات', value: 'PDF · Excel', last: true),
            ]),
            _group('التفضيلات', [
              _tile(Icons.notifications_none_rounded, 'التنبيهات', tone: Tone.gold, value: '3 تذكيرات'),
              _tile(Icons.dark_mode_outlined, 'الوضع الليلي', tone: Tone.indigo, toggle: _dark, onToggle: (v) => setState(() => _dark = v)),
              _tile(Icons.language_rounded, 'اللغة', tone: Tone.sky, value: 'العربية', last: true),
            ]),
            _group('المساعدة', [
              _tile(Icons.support_agent_rounded, 'تواصل معنا'),
              _tile(Icons.info_outline_rounded, 'عن ضماني', value: 'الإصدار 1.0'),
              _tile(Icons.logout_rounded, 'تسجيل الخروج', danger: true, last: true, onTap: () => Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false)),
            ]),
          ]),
        ),
      ],
    );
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
    return InkWell(
      onTap: onTap ?? (toggle != null ? () => onToggle?.call(!toggle) : null),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 20, color: t.fg)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600, color: danger ? AppColors.danger500 : AppColors.textPrimary)),
                if (sub != null) Text(sub, style: AppText.caption),
              ]),
            ),
            if (value != null) ...[Text(value, style: AppText.caption), const SizedBox(width: 4)],
            if (toggle != null)
              AppToggle(value: toggle, onChanged: (v) => onToggle?.call(v))
            else if (!danger)
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
          ]),
        ),
        if (!last) const Divider(height: 1, indent: 50, color: AppColors.divider),
      ]),
    );
  }
}
