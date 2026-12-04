import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/demo_data.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

// ─────────────────────────────── مسح QR ───────────────────────────────

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  bool _qrMode = true;
  bool _flash = false;

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: const Color(0xFF1B2421),
      body: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF26332F), Color(0xFF3B4642), Color(0xFF1B2421)], stops: [0, 0.55, 1])),
          ),
        ),
        Positioned.fill(
          bottom: 234 + bottom,
          child: Center(
            child: Transform.translate(
              offset: const Offset(0, 30),
              child: _Receipt(lineAnim: _line),
            ),
          ),
        ),
        SafeArea(
          child: Column(children: [
            SizedBox(
              height: 60,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  CircleIconButton(Icons.close_rounded, bg: Colors.white.withValues(alpha: 0.16), color: Colors.white, bordered: false, onTap: () => Navigator.of(context).pop()),
                  Expanded(child: Text('امسح رمز الفاتورة', textAlign: TextAlign.center, style: AppText.h3.copyWith(color: Colors.white))),
                  CircleIconButton(_flash ? Icons.flashlight_off_rounded : Icons.flashlight_on_rounded, bg: Colors.white.withValues(alpha: _flash ? 0.32 : 0.16), color: Colors.white, bordered: false, onTap: () => setState(() => _flash = !_flash)),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(17)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.qr_code_2_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(_qrMode ? 'وجّه الكاميرا نحو رمز QR في الفاتورة' : 'صوّر الفاتورة كاملة بوضوح', style: AppText.label.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white)),
              ]),
            ),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + bottom),
            decoration: const BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 12),
              Row(children: [
                Container(width: 48, height: 48, decoration: const BoxDecoration(color: AppColors.success50, shape: BoxShape.circle), child: const Icon(Icons.check_circle_rounded, color: AppColors.success500, size: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('تم التعرف على الفاتورة', style: AppText.title),
                    Text('عالم التقنية · 17 نوفمبر 2026 · 6:42 م', style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                const Money(1149, size: 16),
              ]),
              const SizedBox(height: 12),
              Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  _mode(true, Icons.qr_code_scanner_rounded, 'رمز QR'),
                  const SizedBox(width: 4),
                  _mode(false, Icons.photo_camera_outlined, 'تصوير'),
                ]),
              ),
              const SizedBox(height: 12),
              AppButton('متابعة وإكمال البيانات', icon: Icons.arrow_forward_rounded, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.invoiceForm)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _mode(bool qr, IconData icon, String label) {
    final on = _qrMode == qr;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _qrMode = qr),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(color: on ? AppColors.surface : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: on ? AppShadows.card : null),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: on ? AppColors.primary600 : AppColors.textTertiary),
            const SizedBox(width: 6),
            Text(label, style: AppText.captionMedium.copyWith(fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? AppColors.primary700 : AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.lineAnim});
  final Animation<double> lineAnim;
  @override
  Widget build(BuildContext context) {
    TextStyle s(double size, [FontWeight w = FontWeight.w500, Color c = const Color(0xFF2B2B2B)]) => TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: size, fontWeight: w, height: 1.4, color: c);
    Widget line(String a, String b, [bool bold = false]) => Row(children: [
          Text(a, style: s(9, bold ? FontWeight.w700 : FontWeight.w500)),
          const Spacer(),
          Text(b, style: s(9, bold ? FontWeight.w700 : FontWeight.w500)),
        ]);
    return Container(
      width: 200,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF7F5EF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
        boxShadow: [BoxShadow(color: Color(0x73000000), blurRadius: 34, offset: Offset(0, 18))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('عالم التقنية', style: s(13, FontWeight.w700, const Color(0xFF1E1E1E))),
        Text('فاتورة ضريبية مبسطة', style: s(9, FontWeight.w500, const Color(0xFF555555))),
        Text('الرقم الضريبي: 310122393500003', style: s(8, FontWeight.w400, const Color(0xFF666666))),
        const Divider(height: 10, color: Color(0xFFD9D5CB)),
        line('شاشة ألعاب 27 بوصة', '999.13'),
        line('ضريبة القيمة المضافة 15%', '149.87'),
        const Divider(height: 10, color: Color(0xFFD9D5CB)),
        line('الإجمالي', '1,149.00', true),
        const SizedBox(height: 6),
        SizedBox(
          width: 108,
          height: 108,
          child: Stack(children: [
            Center(child: QrImageView(data: DemoData.zatcaQr(), size: 88, padding: EdgeInsets.zero, backgroundColor: Colors.white)),
            const Positioned.fill(child: CustomPaint(painter: _CornersOnly())),
            AnimatedBuilder(
              animation: lineAnim,
              builder: (_, __) => Positioned(
                left: 10,
                right: 10,
                top: 10 + lineAnim.value * 86,
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: LinearGradient(colors: [AppColors.gold500.withValues(alpha: 0), AppColors.gold500, AppColors.gold500.withValues(alpha: 0)]),
                  ),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 4),
        Text('2026-11-17  18:42', textDirection: TextDirection.ltr, style: s(8, FontWeight.w400, const Color(0xFF777777))),
      ]),
    );
  }
}

class _CornersOnly extends CustomPainter {
  const _CornersOnly();
  @override
  void paint(Canvas canvas, Size size) => CornersPainter().paint(canvas, size);
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────── بيانات الفاتورة ───────────────────────────────

class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({super.key});
  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  final _name = TextEditingController(text: 'شاشة ألعاب 27 بوصة');
  final _serial = TextEditingController();
  int _category = 0;
  int _warranty = 2;
  bool _remind = true;
  bool _returnAlert = true;
  final _reminders = {30: true, 7: true, 1: true};
  static const _cats = ['إلكترونيات', 'أجهزة منزلية', 'أثاث', 'ملابس', 'أخرى'];
  static const _wLabels = ['6 أشهر', 'سنة', 'سنتان', 'مخصص'];
  static const _ends = ['17 مايو 2027', '17 نوفمبر 2027', '17 نوفمبر 2028', 'حدد التاريخ'];

  @override
  void dispose() {
    _name.dispose();
    _serial.dispose();
    super.dispose();
  }

  Widget _auto(String label, String value, {bool last = false, bool ltr = false}) => InfoRow(
        label,
        last: last,
        valueWidget: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(value, textDirection: ltr ? TextDirection.ltr : null, style: AppText.title.copyWith(fontSize: 14)),
          const SizedBox(width: 6),
          const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.primary500),
        ]),
      );

  Widget _field(TextEditingController c, String label, IconData icon, {String? hint, bool focused = false}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppText.captionMedium),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          style: AppText.bodyMedium,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppText.bodyMedium.copyWith(color: AppColors.textTertiary),
            prefixIcon: Icon(icon, size: 20, color: focused ? AppColors.primary600 : AppColors.textTertiary),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: focused ? AppColors.primary500 : AppColors.border, width: focused ? 1.5 : 1)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.primary500, width: 1.5)),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            const TopBar(title: 'بيانات الفاتورة', subtitle: 'الخطوة الأخيرة', actions: [CircleIconButton(Icons.more_vert_rounded, bg: AppColors.bg, bordered: false)]),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.primary200)),
                    child: Row(children: [
                      Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.primary600, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('تمت التعبئة تلقائيًا من رمز QR', style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary800)),
                          Text('راجع البيانات وأكمل معلومات المنتج', style: AppText.caption.copyWith(color: AppColors.primary700)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 2),
                        child: Row(children: [const Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text('بيانات الفاتورة', style: AppText.title)]),
                      ),
                      _auto('المتجر', 'عالم التقنية'),
                      _auto('الرقم الضريبي', '310122393500003', ltr: true),
                      _auto('التاريخ والوقت', '17 نوفمبر 2026 · 6:42 م'),
                      _auto('الإجمالي شامل الضريبة', '1,149.00 ر.س'),
                      _auto('ضريبة القيمة المضافة', '149.87 ر.س', last: true),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [const Icon(Icons.inventory_2_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text('معلومات المنتج', style: AppText.title)]),
                      const SizedBox(height: 14),
                      _field(_name, 'اسم المنتج', Icons.desktop_windows_outlined, focused: true),
                      const SizedBox(height: 14),
                      Text('الفئة', style: AppText.captionMedium),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (var i = 0; i < _cats.length; i++)
                          SelectChip(_cats[i], height: 34, selected: _category == i, icon: _category == i ? Icons.check_rounded : null, onTap: () => setState(() => _category = i)),
                      ]),
                      const SizedBox(height: 14),
                      Text('مدة الضمان', style: AppText.captionMedium),
                      const SizedBox(height: 8),
                      Container(
                        height: 44,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          for (var i = 0; i < _wLabels.length; i++) ...[
                            if (i > 0) const SizedBox(width: 4),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _warranty = i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: _warranty == i ? AppColors.primary600 : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: _warranty == i ? AppShadows.card : null),
                                  child: Text(_wLabels[i], style: AppText.captionMedium.copyWith(fontSize: 13, fontWeight: _warranty == i ? FontWeight.w700 : FontWeight.w500, color: _warranty == i ? Colors.white : AppColors.textSecondary)),
                                ),
                              ),
                            ),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: AppColors.gold100, borderRadius: BorderRadius.circular(12)),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Icon(Icons.info_rounded, size: 18, color: AppColors.gold700),
                          const SizedBox(width: 8),
                          Expanded(child: Text('الحد الأدنى لضمان الأجهزة الكهربائية والإلكترونية في المملكة سنتان.', style: AppText.caption.copyWith(fontWeight: FontWeight.w500, color: AppColors.gold700))),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        const Icon(Icons.event_available_outlined, size: 18, color: AppColors.primary600),
                        const SizedBox(width: 6),
                        Text.rich(
                          TextSpan(children: [const TextSpan(text: 'ينتهي الضمان في '), TextSpan(text: _ends[_warranty], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary700))]),
                          style: AppText.captionMedium.copyWith(fontSize: 13),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      _field(_serial, 'الرقم التسلسلي (اختياري)', Icons.tag_rounded, hint: 'مثال: GM27-QHD-77310'),
                      const SizedBox(height: 14),
                      Material(
                        color: AppColors.bg,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.primary300, width: 1.5)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {},
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(children: [
                              Container(width: 44, height: 44, decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.add_a_photo_outlined, color: AppColors.primary600)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('صورة بطاقة الضمان', style: AppText.title.copyWith(fontSize: 14)),
                                  Text('اختياري — تساعدك عند طلب الصيانة', style: AppText.caption),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(children: [
                      Row(children: [
                        const Icon(Icons.notifications_active_outlined, size: 20, color: AppColors.primary600),
                        const SizedBox(width: 10),
                        Expanded(child: Text('ذكّرني قبل انتهاء الضمان', style: AppText.title.copyWith(fontSize: 14))),
                        AppToggle(value: _remind, onChanged: (v) => setState(() => _remind = v)),
                      ]),
                      if (_remind) ...[
                        const SizedBox(height: 12),
                        Row(children: [
                          for (final d in const [30, 7, 1]) ...[
                            SelectChip(d == 30 ? '30 يوم' : d == 7 ? '7 أيام' : 'يوم واحد', height: 32, selected: _reminders[d]!, icon: _reminders[d]! ? Icons.check_rounded : null, onTap: () => setState(() => _reminders[d] = !_reminders[d]!)),
                            const SizedBox(width: 8),
                          ],
                        ]),
                      ],
                      const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: AppColors.divider)),
                      Row(children: [
                        const Icon(Icons.assignment_return_outlined, size: 20, color: AppColors.primary600),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('تنبيه مهلة الاسترجاع', style: AppText.title.copyWith(fontSize: 14)),
                            Text('7 أيام من تاريخ الشراء', style: AppText.caption),
                          ]),
                        ),
                        AppToggle(value: _returnAlert, onChanged: (v) => setState(() => _returnAlert = v)),
                      ]),
                    ]),
                  ),
                ],
              ),
            ),
            BottomActionBar(child: AppButton('حفظ الفاتورة', icon: Icons.save_outlined, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.success))),
          ]),
        ),
      );
}

// ─────────────────────────────── تم الحفظ ───────────────────────────────

class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key});
  @override
  Widget build(BuildContext context) {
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
              Text(v, style: AppText.title.copyWith(fontSize: 13)),
            ]),
          ),
        );
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: 360,
              height: 290,
              child: Stack(children: [
                dot(60, 70, 10, AppColors.gold500), dot(300, 60, 8, AppColors.chartIndigo), dot(86, 210, 7, AppColors.chartCoral), dot(272, 200, 10, AppColors.primary500),
                dot(40, 140, 6, AppColors.primary500, true), dot(316, 130, 6, AppColors.gold500, true), dot(250, 40, 6, AppColors.chartCoral, true), dot(120, 30, 7, AppColors.primary200),
                Positioned(left: 70, top: 40, child: Container(width: 220, height: 220, decoration: const BoxDecoration(color: AppColors.primary50, shape: BoxShape.circle))),
                Positioned(left: 100, top: 70, child: Container(width: 160, height: 160, decoration: const BoxDecoration(color: AppColors.primary100, shape: BoxShape.circle))),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(children: [
              Text('تم حفظ الفاتورة بنجاح!', style: AppText.h1, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text.rich(
                const TextSpan(children: [
                  TextSpan(text: 'أضفنا '),
                  TextSpan(text: 'شاشة ألعاب 27 بوصة', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  TextSpan(text: ' إلى فواتيرك، وسنذكّرك قبل انتهاء الضمان بـ 30 يومًا.'),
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
                  const ProductTile(icon: Icons.desktop_windows_outlined, size: 46),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('شاشة ألعاب 27 بوصة', style: AppText.title), Text('عالم التقنية · إلكترونيات', style: AppText.caption)])),
                  const StatusBadge(status: WarrantyStatus.active),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  cell('المبلغ', '1,149 ر.س', Icons.payments_outlined),
                  const SizedBox(width: 8),
                  cell('الضمان', 'سنتان', Icons.verified_user_outlined),
                  const SizedBox(width: 8),
                  cell('ينتهي في', 'نوفمبر 2028', Icons.event_outlined),
                ]),
              ]),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(children: [
              AppButton('عرض الفاتورة', onPressed: () => Navigator.of(context).pushNamed(Routes.detailsNew)),
              const SizedBox(height: 10),
              AppButton('العودة للرئيسية', kind: ButtonKind.ghost, onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false, arguments: true)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── طلب ضمان ───────────────────────────────

class ClaimScreen extends StatefulWidget {
  const ClaimScreen({super.key});
  @override
  State<ClaimScreen> createState() => _ClaimScreenState();
}

class _ClaimScreenState extends State<ClaimScreen> {
  int _issue = 1;
  int _via = 0;
  final _desc = TextEditingController(text: 'صوت مرتفع جدًا أثناء العصر، بدأ قبل أسبوع تقريبًا ويزيد مع الحمولة الكبيرة.');
  static const _issues = ['لا يعمل', 'صوت مرتفع', 'تسريب ماء', 'لا يعصر', 'أخرى'];

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String l, bool done) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.primary600, shape: BoxShape.circle),
            child: done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : Text('$n', style: AppText.label.copyWith(fontSize: 12, color: Colors.white)),
          ),
          const SizedBox(width: 6),
          Text(l, style: AppText.label.copyWith(fontSize: 12)),
        ]);
    Widget link() => Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 6), color: AppColors.primary600));
    Widget media(IconData i, Tone t, String l) => Expanded(
          child: Container(
            height: 78,
            decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(i, color: t.fg), const SizedBox(height: 4), Text(l, style: AppText.label.copyWith(fontSize: 10, color: t.fg))]),
          ),
        );
    Widget via(int i, IconData icon, String l) {
      final on = _via == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _via = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 74,
            decoration: BoxDecoration(color: on ? AppColors.primary50 : AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? AppColors.primary500 : AppColors.border, width: on ? 1.5 : 1)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: on ? AppColors.primary600 : AppColors.textSecondary),
              const SizedBox(height: 6),
              Text(l, style: AppText.captionMedium.copyWith(fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? AppColors.primary700 : AppColors.textSecondary)),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: 'طلب ضمان', subtitle: DemoData.washer.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(children: [step(1, 'المشكلة', true), link(), step(2, 'المرفقات', true), link(), step(3, 'الإرسال', false)]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    ProductTile(icon: DemoData.washer.icon, tone: Tone.warning),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(DemoData.washer.name, style: AppText.title.copyWith(fontSize: 14)),
                        Text('الضمان ساري · باقي 8 أيام', style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: AppColors.success500)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ما المشكلة في الجهاز؟', style: AppText.title),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (var i = 0; i < _issues.length; i++)
                        SelectChip(_issues[i], height: 34, selected: _issue == i, icon: i == 1 ? Icons.volume_up_rounded : null, onTap: () => setState(() => _issue = i)),
                    ]),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                      child: Column(children: [
                        TextField(controller: _desc, maxLines: 3, maxLength: 300, onChanged: (_) => setState(() {}), style: AppText.body, decoration: const InputDecoration(border: InputBorder.none, isDense: true, counterText: '')),
                        Align(alignment: AlignmentDirectional.centerEnd, child: Text('${_desc.text.length} / 300', style: AppText.caption.copyWith(color: AppColors.textTertiary))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      media(Icons.videocam_rounded, Tone.indigo, 'فيديو 0:14'),
                      const SizedBox(width: 8),
                      media(Icons.image_rounded, Tone.coral, 'صورة'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          height: 78,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.primary300, width: 1.5)),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_rounded, color: AppColors.primary600), Text('إضافة', style: AppText.label.copyWith(fontSize: 10, color: AppColors.primary600))]),
                        ),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(width: 48, height: 56, decoration: BoxDecoration(color: AppColors.danger50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.danger500, size: 28)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('ملف الضمان جاهز', style: AppText.title), Text('4 صفحات جاهزة للإرسال للمتجر', style: AppText.caption)])),
                      const CircleIconButton(Icons.visibility_outlined, size: 38, iconSize: 20, bg: AppColors.bg, bordered: false),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final x in const ['الفاتورة', 'بطاقة الضمان', 'بيانات المنتج', 'وصف المشكلة'])
                        Container(
                          height: 26,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(13)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.check_rounded, size: 14, color: AppColors.primary600), const SizedBox(width: 4), Text(x, style: AppText.label.copyWith(color: AppColors.primary700))]),
                        ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 14),
                Text('إرسال عبر', style: AppText.title),
                const SizedBox(height: 10),
                Row(children: [via(0, Icons.chat_rounded, 'واتساب'), const SizedBox(width: 8), via(1, Icons.mail_outline_rounded, 'البريد'), const SizedBox(width: 8), via(2, Icons.call_outlined, 'اتصال')]),
              ],
            ),
          ),
          BottomActionBar(child: AppButton('إرسال الطلب للمتجر', icon: Icons.send_rounded, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.tracking))),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── متابعة الطلب ───────────────────────────────

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    Widget st(String title, String? time, int state, {bool last = false}) {
      // state: 0 done · 1 now · 2 later
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 28,
            child: Column(children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: state == 0 ? AppColors.primary600 : state == 1 ? AppColors.gold500 : AppColors.surface,
                  shape: BoxShape.circle,
                  border: state == 2 ? Border.all(color: AppColors.border, width: 2) : null,
                  boxShadow: state == 1 ? const [BoxShadow(color: Color(0x8CF2B441), blurRadius: 10, offset: Offset(0, 3))] : null,
                ),
                child: state == 0 ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : state == 1 ? const Icon(Icons.hourglass_top_rounded, size: 16, color: Colors.white) : null,
              ),
              if (!last) Expanded(child: Container(width: 2, constraints: const BoxConstraints(minHeight: 30), color: state == 0 ? AppColors.primary300 : AppColors.border)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 3, bottom: last ? 0 : 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.title.copyWith(fontSize: 14, color: state == 2 ? AppColors.textTertiary : AppColors.textPrimary)),
                if (time != null) Text(time, style: AppText.caption.copyWith(color: state == 1 ? const Color(0xFF9A5B05) : AppColors.textSecondary)),
              ]),
            ),
          ),
        ]),
      );
    }

    void home() => Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: 'متابعة الطلب', subtitle: 'رقم الطلب: DM-2611-0042', onBack: home),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                  decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(24), boxShadow: AppShadows.float),
                  child: Column(children: [
                    Container(width: 64, height: 64, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle), child: const Icon(Icons.send_rounded, color: Colors.white, size: 30)),
                    const SizedBox(height: 10),
                    Text('تم إرسال طلبك للمتجر', style: AppText.h2.copyWith(color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('أرسلنا ملف الضمان عبر واتساب إلى بيت الأجهزة، وسنخبرك فور تحديث الحالة.', textAlign: TextAlign.center, style: AppText.caption.copyWith(fontSize: 13, height: 21 / 13, color: Colors.white.withValues(alpha: 0.88))),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(children: [Text('حالة الطلب', style: AppText.title), const Spacer(), const StatusBadge(status: WarrantyStatus.expiring, label: 'بانتظار الرد')]),
                    ),
                    st('تم إرسال الطلب', 'اليوم · 7:15 م', 0),
                    st('بانتظار رد المتجر', 'عادة خلال 24 ساعة', 1),
                    st('استلام الجهاز للصيانة', null, 2),
                    st('قيد الإصلاح', null, 2),
                    st('تم الإصلاح', null, 2, last: true),
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(18)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.verified_user_rounded, color: AppColors.primary600),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('طلبك محفوظ كإثبات', style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary800)),
                        Text('سجلنا تاريخ المطالبة قبل انتهاء الضمان (25 نوفمبر 2026)، فحقك محفوظ حتى لو تأخر رد المتجر.', style: AppText.caption.copyWith(height: 19 / 12, color: AppColors.primary800)),
                      ]),
                    ),
                  ]),
                ),
              ],
            ),
          ),
          BottomActionBar(
            child: Row(children: [
              Expanded(child: AppButton('العودة للرئيسية', onPressed: home)),
              const SizedBox(width: 10),
              AppButton('التفاصيل', kind: ButtonKind.secondary, expand: false, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.details, arguments: DemoData.washer)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── الإشعارات ───────────────────────────────

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0;
  bool _allRead = false;

  @override
  Widget build(BuildContext context) {
    Widget n(IconData icon, Tone tone, String title, String body, String time, {bool unread = false, VoidCallback? onTap}) {
      final u = unread && !_allRead;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: u ? BorderSide.none : const BorderSide(color: AppColors.border)),
          elevation: u ? 1 : 0,
          shadowColor: const Color(0x2210201D),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 44, height: 44, decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(14)), child: Icon(icon, size: 22, color: tone.fg)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(title, style: AppText.title.copyWith(fontSize: 14, height: 20 / 14))),
                      if (u) Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.primary600, shape: BoxShape.circle)),
                    ]),
                    const SizedBox(height: 3),
                    Text(body, style: AppText.caption.copyWith(height: 19 / 12)),
                    const SizedBox(height: 3),
                    Text(time, style: AppText.caption.copyWith(fontSize: 11, height: 16 / 11, color: AppColors.textTertiary)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 10), child: Text(t, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w700)));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: 'الإشعارات', actions: [
            Material(
              color: AppColors.primary50,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => setState(() => _allRead = true),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [const Icon(Icons.done_all_rounded, size: 16, color: AppColors.primary700), const SizedBox(width: 4), Text('قراءة الكل', style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.primary700))]),
                ),
              ),
            ),
          ]),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              children: [
                for (final (i, l) in const [(0, 'الكل'), (1, 'الضمانات'), (2, 'الفواتير'), (3, 'العائلة')]) ...[
                  SelectChip(l, count: i == 0 ? 6 : null, selected: _tab == i, onTap: () => setState(() => _tab = i)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                head('اليوم'),
                if (_tab == 0 || _tab == 1)
                  n(Icons.schedule_rounded, Tone.warning, 'ضمان الغسالة ينتهي بعد 8 أيام', 'غسالة أوتوماتيك 9 كيلو · بيت الأجهزة — راجع الجهاز واطلب الصيانة قبل انتهاء الضمان.', '9:00 ص',
                      unread: true, onTap: () => Navigator.of(context).pushNamed(Routes.details, arguments: DemoData.washer)),
                if (_tab == 0 || _tab == 1)
                  n(Icons.assignment_return_rounded, Tone.indigo, 'باقي 5 أيام على مهلة الاسترجاع', 'سماعة لاسلكية · عالم التقنية — إذا ما ناسبتك تقدر ترجعها قبل 22 نوفمبر.', '10:30 ص', unread: true),
                head('هذا الأسبوع'),
                if (_tab == 0 || _tab == 2) n(Icons.receipt_long_rounded, Tone.primary, 'تم حفظ فاتورة جديدة', 'جوال ذكي 256 جيجا · 3,799 ر.س — الضمان سنتان حتى نوفمبر 2028.', 'أمس'),
                if (_tab == 0 || _tab == 3) n(Icons.family_restroom_rounded, Tone.coral, 'سارة أضافت فاتورة للعائلة', 'فرن كهربائي · بيت الأجهزة — أصبحت متاحة لكل أفراد العائلة.', 'الأحد'),
                if (_tab == 0 || _tab == 2) n(Icons.insights_rounded, Tone.sky, 'تقرير أكتوبر جاهز', 'صرفت 2,050 ر.س في أكتوبر، أقل بـ 18% من سبتمبر.', 'السبت'),
                if (_tab == 0) n(Icons.cloud_done_rounded, Tone.primary, 'تم النسخ الاحتياطي', '17 فاتورة محفوظة في السحابة بأمان.', 'السبت'),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
