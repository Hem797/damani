import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/cloud.dart';
import '../data/device.dart';
import '../data/rate_limit.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import '../data/text_clean.dart';
import 'main_shell.dart' show EmptyState;

// ─────────────────────────────── مسح QR ───────────────────────────────

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.photoMode = false});
  final bool photoMode;
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
  late bool _qrMode = !widget.photoMode;
  bool _flash = false;
  bool _noCamera = false;
  InvoiceDraft? _draft;
  bool _invalid = false;

  @override
  void dispose() {
    _line.dispose();
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    if (_draft != null) return;
    for (final b in cap.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final d = DemoData.parseZatcaQr(raw);
      setState(() {
        _draft = d;
        _invalid = d == null;
      });
      if (d != null) _camera.stop();
      return;
    }
  }

  void _retry() {
    setState(() {
      _draft = null;
      _invalid = false;
    });
    if (!_noCamera) _camera.start();
  }

  void _useDemo() => setState(() {
        _draft = DemoData.parseZatcaQr(DemoData.zatcaQr());
        _invalid = false;
      });

  Future<void> _photo(ImageSource src) async {
    final path = await Device.pickImage(src);
    if (path == null || !mounted) return;
    Navigator.of(context).pushReplacementNamed(Routes.invoiceForm, arguments: InvoiceDraft(image: path, date: DateTime.now()));
  }

  void _continue() => Navigator.of(context).pushReplacementNamed(Routes.invoiceForm, arguments: _draft);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final d = _draft;
    return Scaffold(
      backgroundColor: const Color(0xFF1B2421),
      body: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF26332F), Color(0xFF3B4642), Color(0xFF1B2421)], stops: [0, 0.55, 1])),
          ),
        ),
        // الكاميرا الحقيقية — وإذا ما كانت متاحة نعرض فاتورة تجريبية
        if (!_noCamera)
          Positioned.fill(
            child: MobileScanner(
              controller: _camera,
              onDetect: _onDetect,
              errorBuilder: (context, error) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !_noCamera) setState(() => _noCamera = true);
                });
                return const SizedBox.shrink();
              },
              placeholderBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        Positioned.fill(
          bottom: 250 + bottom,
          child: Center(
            child: Transform.translate(
              offset: const Offset(0, 30),
              child: _noCamera ? _Receipt(lineAnim: _line) : _ScanFrame(lineAnim: _line, found: d != null),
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
                  Expanded(child: Text(_qrMode ? 'امسح رمز الفاتورة' : 'صوّر الفاتورة', textAlign: TextAlign.center, style: AppText.h3.copyWith(color: Colors.white))),
                  CircleIconButton(
                    _flash ? Icons.flashlight_off_rounded : Icons.flashlight_on_rounded,
                    bg: Colors.white.withValues(alpha: _flash ? 0.32 : 0.16),
                    color: Colors.white,
                    bordered: false,
                    onTap: _noCamera
                        ? null
                        : () {
                            _camera.toggleTorch();
                            setState(() => _flash = !_flash);
                          },
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(17)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_noCamera ? Icons.videocam_off_outlined : Icons.qr_code_2_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  _noCamera ? 'الكاميرا غير متاحة — جرّب بالفاتورة التجريبية' : (_qrMode ? 'وجّه الكاميرا نحو رمز QR في الفاتورة' : 'صوّر الفاتورة كاملة بوضوح'),
                  style: AppText.label.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white),
                ),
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
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 12),
                if (_qrMode) _status(d),
                if (_qrMode) const SizedBox(height: 12),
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
                if (!_qrMode)
                  Row(children: [
                    Expanded(child: AppButton('التقاط صورة', icon: Icons.photo_camera_rounded, onPressed: () => _photo(ImageSource.camera))),
                    const SizedBox(width: 10),
                    AppButton('المعرض', kind: ButtonKind.secondary, expand: false, icon: Icons.photo_library_outlined, onPressed: () => _photo(ImageSource.gallery)),
                  ])
                else if (d != null)
                  AppButton('متابعة وإكمال البيانات', icon: Icons.arrow_forward_rounded, onPressed: _continue)
                else if (_noCamera)
                  AppButton('تجربة بالفاتورة التجريبية', icon: Icons.receipt_long_rounded, onPressed: _useDemo)
                else
                  AppButton('إدخال يدوي بدلًا من المسح', kind: ButtonKind.outline, icon: Icons.edit_note_rounded, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.invoiceForm)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _status(InvoiceDraft? d) {
    if (d != null) {
      final when = d.date == null ? '' : ' · ${fmtDate(d.date!)} · ${fmtTime(d.date!)}';
      return Row(children: [
        Container(width: 48, height: 48, decoration: BoxDecoration(color: AppColors.success50, shape: BoxShape.circle), child: const Icon(Icons.check_circle_rounded, color: AppColors.success500, size: 28)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('تم التعرف على الفاتورة', style: AppText.title),
            Text('${d.store}$when', style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        Money(d.total ?? 0, size: 16),
        const SizedBox(width: 4),
        IconButton(onPressed: _retry, tooltip: 'إعادة المسح', icon: Icon(Icons.refresh_rounded, color: AppColors.textTertiary)),
      ]);
    }
    final (icon, tone, title, sub) = _invalid
        ? (Icons.error_outline_rounded, Tone.danger, 'هذا الرمز مو فاتورة ضريبية', 'امسح رمز QR المطبوع أسفل الفاتورة')
        : (Icons.qr_code_scanner_rounded, Tone.primary, 'جاهز للمسح', 'يقرأ رمز هيئة الزكاة والضريبة تلقائيًا');
    return Row(children: [
      Container(width: 48, height: 48, decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle), child: Icon(icon, color: tone.fg, size: 26)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.title), Text(sub, style: AppText.caption)])),
      if (_invalid) TextButton(onPressed: _retry, child: const Text('إعادة')),
    ]);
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

/// إطار المسح فوق الكاميرا.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame({required this.lineAnim, required this.found});
  final Animation<double> lineAnim;
  final bool found;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 240,
        height: 240,
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: _CornersOnly())),
          if (found)
            Center(child: Container(width: 72, height: 72, decoration: const BoxDecoration(color: AppColors.success500, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, color: Colors.white, size: 44)))
          else
            AnimatedBuilder(
              animation: lineAnim,
              builder: (_, __) => Positioned(
                left: 16,
                right: 16,
                top: 16 + lineAnim.value * 204,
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
      );
}

/// فاتورة تجريبية تظهر إذا الكاميرا غير متاحة (مثل نسخة المتصفح).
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
    final now = DateTime.now();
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
        Text('${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}  ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
            textDirection: TextDirection.ltr, style: s(8, FontWeight.w400, const Color(0xFF777777))),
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
    final m = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('مدة الضمان', style: AppText.h3),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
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
      Device.toast(context, 'أكمل الحقول المطلوبة: اسم المنتج والمتجر والمبلغ', icon: Icons.error_outline_rounded);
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
                  Text(path == null ? sub : 'تمت الإضافة · اضغط للتغيير', style: AppText.caption.copyWith(color: path == null ? null : AppColors.success500)),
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
    final wLabels = ['6 أشهر', 'سنة', 'سنتان', presetIndex < 0 ? monthsWord(_warrantyMonths) : 'مخصص'];
    final selected = presetIndex < 0 ? 3 : presetIndex;
    final electronic = _category <= 1;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: 'بيانات الفاتورة', subtitle: _qr ? 'الخطوة الأخيرة' : 'إدخال الفاتورة'),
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
                        Text(_qr ? 'تمت التعبئة تلقائيًا من رمز QR' : (_invoiceImage != null ? 'صورة الفاتورة محفوظة' : 'إدخال يدوي'), style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary800)),
                        Text(_qr ? 'راجع البيانات وأكمل معلومات المنتج' : 'أكمل بيانات الفاتورة والمنتج', style: AppText.caption.copyWith(color: AppColors.primary700)),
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
                      child: Row(children: [Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text('بيانات الفاتورة', style: AppText.title)]),
                    ),
                    if (_qr) ...[
                      _auto('المتجر', _d.store ?? '-'),
                      if (_d.vatNo != null) _auto('الرقم الضريبي', _d.vatNo!, ltr: true),
                      _auto('التاريخ والوقت', '${fmtDate(_date)} · ${fmtTime(_date)}'),
                      _auto('الإجمالي شامل الضريبة', '${fmt(_d.total ?? 0, 2)} ر.س'),
                      _auto('ضريبة القيمة المضافة', '${fmt(_d.vat ?? (_d.total ?? 0) * 15 / 115, 2)} ر.س', last: true),
                    ] else ...[
                      _field(_store, 'المتجر', Icons.storefront_outlined, hint: 'مثال: عالم التقنية', required: true),
                      const SizedBox(height: 14),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: _field(_total, 'المبلغ الإجمالي', Icons.payments_outlined, hint: '0.00', required: true, maxLength: 12, keyboard: const TextInputType.numberWithOptions(decimal: true), suffix: 'ر.س', formatter: const DecimalDigitsFormatter())),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('تاريخ الشراء', style: AppText.captionMedium),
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
                      _field(_invoiceNo, 'رقم الفاتورة (اختياري)', Icons.numbers_rounded, hint: 'مثال: INV-26-118842', maxLength: TextLimits.invoiceNo),
                      const SizedBox(height: 14),
                      _photoTile('صورة الفاتورة', 'اختياري — نسخة واضحة تغنيك عن الورق', _invoiceImage, (p) => setState(() => _invoiceImage = p)),
                    ],
                  ]),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Icon(Icons.inventory_2_outlined, size: 20, color: AppColors.primary600), const SizedBox(width: 8), Text('معلومات المنتج', style: AppText.title)]),
                    const SizedBox(height: 14),
                    _field(_name, 'اسم المنتج', iconFor(_name.text, categories[_category]), hint: 'مثال: شاشة ألعاب 27 بوصة', required: true),
                    const SizedBox(height: 14),
                    Text('الفئة', style: AppText.captionMedium),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (var i = 0; i < categories.length; i++)
                        SelectChip(categories[i], height: 34, selected: _category == i, icon: _category == i ? Icons.check_rounded : null, onTap: () => setState(() => _category = i)),
                    ]),
                    const SizedBox(height: 14),
                    Text('مدة الضمان', style: AppText.captionMedium),
                    const SizedBox(height: 8),
                    Container(
                      height: 44,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        for (var i = 0; i < wLabels.length; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => i == 3 ? _customWarranty() : setState(() => _warrantyMonths = _presets[i]),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: selected == i ? AppColors.primary600 : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: selected == i ? AppShadows.card : null),
                                child: Text(wLabels[i], style: AppText.captionMedium.copyWith(fontSize: 13, fontWeight: selected == i ? FontWeight.w700 : FontWeight.w500, color: selected == i ? Colors.white : AppColors.textSecondary)),
                              ),
                            ),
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
                          Expanded(child: Text('الحد الأدنى لضمان الأجهزة الكهربائية والإلكترونية في المملكة سنتان.', style: AppText.caption.copyWith(fontWeight: FontWeight.w500, color: AppColors.gold700))),
                        ]),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(Icons.event_available_outlined, size: 18, color: AppColors.primary600),
                      const SizedBox(width: 6),
                      Text.rich(
                        TextSpan(children: [const TextSpan(text: 'ينتهي الضمان في '), TextSpan(text: fmtDate(_ends), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary700))]),
                        style: AppText.captionMedium.copyWith(fontSize: 13),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    _field(_serial, 'الرقم التسلسلي (اختياري)', Icons.tag_rounded, hint: 'مثال: GM27-QHD-77310', maxLength: TextLimits.serial),
                    const SizedBox(height: 14),
                    _photoTile('صورة بطاقة الضمان', 'اختياري — تساعدك عند طلب الصيانة', _warrantyImage, (p) => setState(() => _warrantyImage = p)),
                  ]),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(children: [
                    Row(children: [
                      Icon(Icons.notifications_active_outlined, size: 20, color: AppColors.primary600),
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
                    Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: AppColors.divider)),
                    Row(children: [
                      Icon(Icons.assignment_return_outlined, size: 20, color: AppColors.primary600),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('مدة الاسترجاع (اختياري)', style: AppText.title.copyWith(fontSize: 14)),
                          Text(
                            _returnDays == 0 ? 'بدون تنبيه استرجاع' : '${daysWord(_returnDays)} من تاريخ الشراء — ننبهك قبل نهايتها بيومين',
                            style: AppText.caption,
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      SelectChip('بدون', height: 32, selected: _returnDays == 0, onTap: () => setState(() => _returnDays = 0)),
                      for (final d in _returnPresets)
                        SelectChip(daysWord(d), height: 32, selected: _returnDays == d, icon: _returnDays == d ? Icons.check_rounded : null, onTap: () => setState(() => _returnDays = d)),
                      SelectChip(
                        _returnDays != 0 && !_returnPresets.contains(_returnDays) ? daysWord(_returnDays) : 'عدد آخر',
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
          BottomActionBar(child: AppButton(_saving ? 'جاري الحفظ في حسابك...' : 'حفظ الفاتورة', icon: Icons.save_outlined, loading: _saving, onPressed: _save)),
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
      setState(() => _error = 'اكتب رقم من 1 إلى ${widget.max}');
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('مدة الاسترجاع', style: AppText.h3),
        content: TextField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 3,
          inputFormatters: const [IntDigitsFormatter()],
          textDirection: TextDirection.ltr,
          onSubmitted: (_) => _done(),
          decoration: InputDecoration(counterText: '', hintText: 'عدد الأيام', suffixText: 'يوم', errorText: _error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
          TextButton(onPressed: _done, child: const Text('تم')),
        ],
      );
}

// ─────────────────────────────── تم الحفظ ───────────────────────────────

class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key, required this.productId});
  final String productId;
  @override
  Widget build(BuildContext context) {
    final p = store.byId(productId);
    if (p == null) return const _Missing();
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
                  Cloud.instance.statusOf(p.id) == SaveResult.pending ? 'انحفظت الفاتورة على جوالك' : 'تم حفظ الفاتورة بنجاح!',
                  style: AppText.h1,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'أضفنا '),
                  TextSpan(text: p.name, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  TextSpan(text: firstReminder == null ? ' إلى فواتيرك.' : ' إلى فواتيرك، وسنذكّرك قبل انتهاء الضمان بـ ${daysWord(firstReminder)}.'),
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
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis), Text('${p.store} · ${p.category}', style: AppText.caption)])),
                  StatusBadge(status: p.status),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  cell('المبلغ', '${fmt(p.price)} ر.س', Icons.payments_outlined),
                  const SizedBox(width: 8),
                  cell('الضمان', monthsWord(p.warrantyMonths), Icons.verified_user_outlined),
                  const SizedBox(width: 8),
                  cell('ينتهي في', fmtMonth(p.ends), Icons.event_outlined),
                ]),
              ]),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: SyncStatusChip(productId: p.id)),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(children: [
              AppButton('عرض الفاتورة', onPressed: () {
                nav.pushNamedAndRemoveUntil(Routes.home, (_) => false);
                nav.pushNamed(Routes.details, arguments: p.id);
              }),
              const SizedBox(height: 10),
              AppButton('العودة للرئيسية', kind: ButtonKind.ghost, onPressed: () => nav.pushNamedAndRemoveUntil(Routes.home, (_) => false, arguments: p.id)),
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
            SaveResult.synced => (Icons.cloud_done_rounded, AppColors.success500, 'محفوظة في حسابك — السيرفر أكّد الحفظ'),
            SaveResult.pending => (Icons.cloud_upload_outlined, AppColors.gold500, 'محفوظة على جوالك، وبترتفع لحسابك أول ما يرجع النت'),
            SaveResult.local => (Icons.phone_iphone_rounded, AppColors.primary600, 'محفوظة على جوالك'),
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
                    onPressed: () => cloud.saveNow(),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 40)),
                    child: const Text('حاول الحين'),
                  ),
              ]),
            ),
          );
        },
      );
}

/// تظهر إذا المنتج أو الطلب انحذف.
class _Missing extends StatelessWidget {
  const _Missing();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const TopBar(title: ''),
            Expanded(
              child: Center(
                child: EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'ما لقينا هذي الفاتورة',
                  sub: 'يمكن انحذفت',
                  action: 'الرئيسية',
                  onAction: () => Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false),
                ),
              ),
            ),
          ]),
        ),
      );
}

// ─────────────────────────────── طلب ضمان ───────────────────────────────

class ClaimScreen extends StatefulWidget {
  const ClaimScreen({super.key, required this.productId});
  final String productId;
  @override
  State<ClaimScreen> createState() => _ClaimScreenState();
}

class _ClaimScreenState extends State<ClaimScreen> {
  int _issue = 0;
  int _via = 0;
  final _desc = TextEditingController();
  final _images = <String>[];
  static const _issues = ['لا يعمل', 'صوت مرتفع', 'عطل في الشاشة', 'مشكلة في البطارية', 'تسريب', 'أخرى'];
  static const _vias = ['واتساب', 'البريد', 'نسخ النص'];

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  String _message(Product p) {
    final b = StringBuffer('السلام عليكم، أرغب بطلب صيانة/ضمان للمنتج التالي:\n\n')
      ..writeln('المنتج: ${p.name}')
      ..writeln('المتجر: ${p.store}')
      ..writeln('تاريخ الشراء: ${fmtDate(p.purchased)}')
      ..writeln('المبلغ: ${fmt(p.price, 2)} ر.س');
    if (p.invoiceNo != null) b.writeln('رقم الفاتورة: ${p.invoiceNo}');
    if (p.serial != null) b.writeln('الرقم التسلسلي: ${p.serial}');
    b
      ..writeln('ينتهي الضمان: ${fmtDate(p.ends)}${p.status == WarrantyStatus.expired ? ' (منتهي)' : ' (ساري)'}')
      ..writeln()
      ..writeln('المشكلة: ${_issues[_issue]}');
    final desc = cleanMultiline(_desc.text, max: TextLimits.description);
    if (desc.isNotEmpty) b.writeln('الوصف: $desc');
    if (_images.isNotEmpty) b.writeln('مرفق ${_images.length} صورة للمشكلة.');
    b
      ..writeln()
      ..write('— أُرسل عبر تطبيق ضماني');
    return b.toString();
  }

  Future<void> _send(Product p) async {
    // حد للرسائل (القاعدة 15): ما يرسل طلبات صيانة ورا بعض ويزعج المتجر
    try {
      Limits.claims.hit();
    } on RateLimited catch (e) {
      Device.toast(context, e.message, icon: Icons.hourglass_bottom_rounded);
      return;
    }
    final text = _message(p);
    final nav = Navigator.of(context);
    final c = Claim(id: store.newId(), productId: p.id, issue: _issues[_issue], description: cleanMultiline(_desc.text, max: TextLimits.description), via: _vias[_via], createdAt: DateTime.now(), images: List.of(_images));
    switch (_via) {
      case 0:
        if (!await Device.whatsapp(text) && mounted) await Device.copy(context, text, message: 'ما قدرنا نفتح واتساب — نسخنا الطلب لك');
      case 1:
        if (!await Device.email(subject: 'طلب صيانة: ${p.name}', body: text) && mounted) await Device.copy(context, text, message: 'ما قدرنا نفتح البريد — نسخنا الطلب لك');
      default:
        if (mounted) await Device.copy(context, text, message: 'تم نسخ الطلب — الصقه في محادثة المتجر');
    }
    store.addClaim(c);
    unawaited(Cloud.instance.saveNow());
    nav.pushReplacementNamed(Routes.tracking, arguments: c.id);
  }

  @override
  Widget build(BuildContext context) {
    final p = store.byId(widget.productId);
    if (p == null) return const _Missing();
    final hasDetails = _desc.text.trim().isNotEmpty || _images.isNotEmpty;
    Widget step(int n, String l, bool done) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: done ? AppColors.primary600 : AppColors.surface, shape: BoxShape.circle, border: done ? null : Border.all(color: AppColors.primary300, width: 1.5)),
            child: done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : Text('$n', style: AppText.label.copyWith(fontSize: 12, color: AppColors.primary700)),
          ),
          const SizedBox(width: 6),
          Text(l, style: AppText.label.copyWith(fontSize: 12)),
        ]);
    Widget link(bool on) => Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 6), color: on ? AppColors.primary600 : AppColors.border));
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

    final (statusText, statusColor) = switch (p.status) {
      WarrantyStatus.active => ('الضمان ساري · باقي ${daysWord(p.daysLeft)}', AppColors.success500),
      WarrantyStatus.expiring => ('الضمان ساري · باقي ${daysWord(p.daysLeft)} فقط', AppColors.warningText),
      WarrantyStatus.expired => ('الضمان منتهي — غالبًا الصيانة بمقابل', AppColors.danger500),
    };
    final included = ['الفاتورة', if (p.warrantyImage != null) 'بطاقة الضمان', 'بيانات المنتج', if (hasDetails) 'وصف المشكلة'];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: 'طلب ضمان', subtitle: p.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(children: [step(1, 'المشكلة', true), link(hasDetails), step(2, 'المرفقات', hasDetails), link(false), step(3, 'الإرسال', false)]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    ProductTile(icon: p.icon, tone: p.tone),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: AppText.title.copyWith(fontSize: 14)),
                        Text(statusText, style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: statusColor)),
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
                      for (var i = 0; i < _issues.length; i++) SelectChip(_issues[i], height: 34, selected: _issue == i, icon: _issue == i ? Icons.check_rounded : null, onTap: () => setState(() => _issue = i)),
                    ]),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                      child: Column(children: [
                        TextField(
                          controller: _desc,
                          maxLines: 3,
                          maxLength: 300,
                          inputFormatters: const [LatinDigitsFormatter()],
                          onChanged: (_) => setState(() {}),
                          style: AppText.body,
                          decoration: InputDecoration(border: InputBorder.none, isDense: true, counterText: '', hintText: 'اكتب وصفًا مختصرًا: متى بدأت المشكلة؟ وكيف تظهر؟', hintStyle: AppText.body.copyWith(color: AppColors.textTertiary)),
                        ),
                        Align(alignment: AlignmentDirectional.centerEnd, child: Text('${_desc.text.length} / 300', style: AppText.caption.copyWith(color: AppColors.textTertiary))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 78,
                      child: ListView(scrollDirection: Axis.horizontal, children: [
                        for (final img in _images)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: Stack(children: [
                              GestureDetector(onTap: () => showImageViewer(context, img), child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 78, height: 78, child: AttachmentImage(img)))),
                              PositionedDirectional(
                                top: 4,
                                end: 4,
                                child: GestureDetector(
                                  onTap: () => setState(() => _images.remove(img)),
                                  child: Container(width: 22, height: 22, decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.6), shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 14, color: Colors.white)),
                                ),
                              ),
                            ]),
                          ),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () async {
                            final path = await Device.pickImageWithSheet(context, title: 'صورة للمشكلة');
                            if (path != null) setState(() => _images.add(path));
                          },
                          child: Container(
                            width: 96,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.primary300, width: 1.5)),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(Icons.add_a_photo_outlined, color: AppColors.primary600),
                              const SizedBox(height: 4),
                              Text('إضافة صورة', style: AppText.label.copyWith(fontSize: 10, color: AppColors.primary600)),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(width: 48, height: 56, decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(10)), child: Icon(Icons.description_outlined, color: AppColors.primary600, size: 28)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('رسالة الطلب جاهزة', style: AppText.title), Text('فيها كل بيانات الفاتورة والضمان', style: AppText.caption)])),
                      CircleIconButton(
                        Icons.visibility_outlined,
                        size: 38,
                        iconSize: 20,
                        bg: AppColors.bg,
                        bordered: false,
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppColors.surface,
                            title: Text('معاينة الطلب', style: AppText.h3),
                            content: SingleChildScrollView(child: Text(_message(p), style: AppText.body.copyWith(height: 1.7))),
                            actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('تمام'))],
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final x in included)
                        Container(
                          height: 26,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(13)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.check_rounded, size: 14, color: AppColors.primary600), const SizedBox(width: 4), Text(x, style: AppText.label.copyWith(color: AppColors.primary700))]),
                        ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 14),
                Text('إرسال عبر', style: AppText.title),
                const SizedBox(height: 10),
                Row(children: [via(0, Icons.chat_rounded, _vias[0]), const SizedBox(width: 8), via(1, Icons.mail_outline_rounded, _vias[1]), const SizedBox(width: 8), via(2, Icons.content_copy_rounded, _vias[2])]),
              ],
            ),
          ),
          BottomActionBar(child: AppButton('إرسال الطلب للمتجر', icon: Icons.send_rounded, onPressed: () => _send(p))),
        ]),
      ),
    );
  }
}

// ─────────────────────────────── متابعة الطلب ───────────────────────────────

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key, required this.claimId});
  final String claimId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    void home() => Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false);
    final c = store.claimById(claimId);
    final p = c == null ? null : store.byId(c.productId);
    if (c == null || p == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            TopBar(title: 'متابعة الطلب', onBack: home),
            const Expanded(child: Center(child: EmptyState(icon: Icons.build_circle_outlined, title: 'ما عندك طلبات صيانة', sub: 'افتح أي منتج واضغط «طلب صيانة»'))),
          ]),
        ),
      );
    }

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
                if (time != null) Text(time, style: AppText.caption.copyWith(color: state == 1 ? AppColors.warningText : AppColors.textSecondary)),
              ]),
            ),
          ),
        ]),
      );
    }

    final hints = ['${relativeDay(c.createdAt)} · ${fmtTime(c.createdAt)}', 'عادة خلال 24 ساعة', 'سلّم الجهاز لمركز الصيانة', 'المدة تختلف حسب العطل', 'استلم جهازك وتأكد منه'];
    final inTime = dateOnly(c.createdAt).isBefore(p.ends) || dateOnly(c.createdAt) == p.ends;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: 'متابعة الطلب', subtitle: 'رقم الطلب: ${c.number}', onBack: home),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                  decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(24), boxShadow: AppShadows.float),
                  child: Column(children: [
                    Container(width: 64, height: 64, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle), child: Icon(c.done ? Icons.build_circle_rounded : Icons.send_rounded, color: Colors.white, size: 30)),
                    const SizedBox(height: 10),
                    Text(c.done ? 'تم إصلاح جهازك 🎉' : 'تم إرسال طلبك للمتجر', style: AppText.h2.copyWith(color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      c.done ? 'نتمنى إن ${p.name} رجع أحسن من قبل.' : 'أرسلت ملف الضمان عبر ${c.via} إلى ${p.store}. حدّث الحالة هنا أول ما يردّون عليك.',
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(fontSize: 13, height: 21 / 13, color: Colors.white.withValues(alpha: 0.88)),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(children: [
                        Text('حالة الطلب', style: AppText.title),
                        const Spacer(),
                        StatusBadge(status: c.done ? WarrantyStatus.active : WarrantyStatus.expiring, label: c.done ? 'مكتمل' : claimStages[c.stage]),
                      ]),
                    ),
                    for (var i = 0; i < claimStages.length; i++)
                      st(claimStages[i], i <= c.stage || i == c.stage + 1 ? hints[i] : null, c.done ? 0 : (i < c.stage ? 0 : i == c.stage ? 1 : 2), last: i == claimStages.length - 1),
                    if (!c.done) ...[
                      const SizedBox(height: 12),
                      AppButton('تحديث الحالة: ${claimStages[c.stage + 1]}', kind: ButtonKind.secondary, icon: Icons.update_rounded, height: 46, onPressed: () => store.advanceClaim(c.id)),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: inTime ? AppColors.primary50 : AppColors.warning50, borderRadius: BorderRadius.circular(18)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.verified_user_rounded, color: inTime ? AppColors.primary600 : AppColors.warning500),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(inTime ? 'طلبك محفوظ كإثبات' : 'الطلب بعد انتهاء الضمان', style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary800)),
                        Text(
                          inTime
                              ? 'سجلنا تاريخ المطالبة (${fmtDate(c.createdAt)}) قبل انتهاء الضمان (${fmtDate(p.ends)})، فحقك محفوظ حتى لو تأخر رد المتجر.'
                              : 'انتهى الضمان في ${fmtDate(p.ends)}، فالصيانة غالبًا بمقابل. اسأل المتجر عن التكلفة قبل التسليم.',
                          style: AppText.caption.copyWith(height: 19 / 12, color: AppColors.primary800),
                        ),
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
              AppButton('التفاصيل', kind: ButtonKind.secondary, expand: false, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.details, arguments: p.id)),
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

  bool _inTab(AppNotice n) => switch (_tab) {
        1 => n.kind == NoticeKind.warranty,
        2 => n.kind == NoticeKind.invoice || n.kind == NoticeKind.report,
        3 => n.kind == NoticeKind.claim,
        _ => true,
      };

  void _open(AppNotice n) {
    store.markRead([n]);
    if (n.productId != null) {
      Navigator.of(context).pushNamed(Routes.details, arguments: n.productId);
    } else if (n.claimId != null) {
      Navigator.of(context).pushNamed(Routes.tracking, arguments: n.claimId);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final all = store.notices;
    final list = all.where(_inTab).toList();
    final unread = store.unreadCount;
    final t = today;
    final groups = <String, List<AppNotice>>{};
    for (final n in list) {
      final diff = t.difference(dateOnly(n.time)).inDays;
      groups.putIfAbsent(diff <= 0 ? 'اليوم' : diff < 7 ? 'هذا الأسبوع' : 'أقدم', () => []).add(n);
    }

    Widget item(AppNotice n) {
      final u = !store.isRead(n);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: u ? BorderSide.none : BorderSide(color: AppColors.border)),
          elevation: u ? 1 : 0,
          shadowColor: const Color(0x2210201D),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _open(n),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 44, height: 44, decoration: BoxDecoration(color: n.tone.bg, borderRadius: BorderRadius.circular(14)), child: Icon(n.icon, size: 22, color: n.tone.fg)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(n.title, style: AppText.title.copyWith(fontSize: 14, height: 20 / 14))),
                      if (u) Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.primary600, shape: BoxShape.circle)),
                    ]),
                    const SizedBox(height: 3),
                    Text(n.body, style: AppText.caption.copyWith(height: 19 / 12)),
                    const SizedBox(height: 3),
                    Text(dateOnly(n.time) == t ? fmtTime(n.time) : relativeDay(n.time), style: AppText.caption.copyWith(fontSize: 11, height: 16 / 11, color: AppColors.textTertiary)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }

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
                onTap: unread == 0 ? null : () => store.markRead(all),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [Icon(Icons.done_all_rounded, size: 16, color: AppColors.primary700), const SizedBox(width: 4), Text('قراءة الكل', style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.primary700))]),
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
                for (final (i, l) in const [(0, 'الكل'), (1, 'الضمانات'), (2, 'الفواتير'), (3, 'طلبات الصيانة')]) ...[
                  SelectChip(l, count: i == 0 && unread > 0 ? unread : null, selected: _tab == i, onTap: () => setState(() => _tab = i)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(child: EmptyState(icon: Icons.notifications_none_rounded, title: 'ما فيه إشعارات هنا', sub: 'بننبهك قبل انتهاء أي ضمان أو مهلة استرجاع'))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      for (final e in groups.entries) ...[
                        Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 10), child: Text(e.key, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w700))),
                        for (final n in e.value) item(n),
                      ],
                    ],
                  ),
          ),
        ]),
      ),
    );
  }
}
