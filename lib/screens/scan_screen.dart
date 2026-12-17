import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/device.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.photoMode = false});
  final bool photoMode;
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
  late bool _qrMode = !widget.photoMode;
  bool _flash = false;
  bool _noCamera = false;
  bool _denied = false; // المستخدم رفض إذن الكاميرا
  bool _toSettings = false;
  InvoiceDraft? _draft;
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// رجع من إعدادات الجوال: يمكن سمح بالكاميرا، فنجرّبها من جديد.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_toSettings) return;
    setState(() => _toSettings = _denied = _noCamera = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    return StatusBar.onDark(child: Scaffold(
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
                  if (!mounted || _noCamera) return;
                  setState(() {
                    _noCamera = true;
                    _denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
                  });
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
              child: _noCamera && !_denied ? _Receipt(lineAnim: _line) : _ScanFrame(lineAnim: _line, found: d != null),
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
                  CircleIconButton(Icons.close_rounded, label: tr('إغلاق', 'Close'), bg: Colors.white.withValues(alpha: 0.16), color: Colors.white, bordered: false, onTap: () => Navigator.of(context).pop()),
                  Expanded(child: Text(_qrMode ? tr('امسح رمز الفاتورة', 'Scan the invoice code') : tr('صوّر الفاتورة', 'Photograph the invoice'), textAlign: TextAlign.center, style: AppText.h3.copyWith(color: Colors.white))),
                  CircleIconButton(
                    _flash ? Icons.flashlight_off_rounded : Icons.flashlight_on_rounded,
                    label: _flash ? tr('إطفاء الكشاف', 'Turn off flashlight') : tr('تشغيل الكشاف', 'Turn on flashlight'),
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
                  _denied
                      ? tr('الكاميرا مو مسموحة لضماني', 'Damani isn’t allowed to use the camera')
                      : _noCamera ? tr('الكاميرا غير متاحة — جرّب بالفاتورة التجريبية', 'Camera not available — try the sample invoice') : (_qrMode ? tr('وجّه الكاميرا نحو رمز QR في الفاتورة', 'Point the camera at the QR code on the invoice') : tr('صوّر الفاتورة كاملة بوضوح', 'Get the whole invoice clearly in the photo')),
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
                const SheetHandle(),
                const SizedBox(height: 12),
                if (_qrMode) _status(d),
                if (_qrMode) const SizedBox(height: 12),
                Container(
                  height: 48,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _mode(true, Icons.qr_code_scanner_rounded, tr('رمز QR', 'QR code')),
                    const SizedBox(width: 4),
                    _mode(false, Icons.photo_camera_outlined, tr('تصوير', 'Photo')),
                  ]),
                ),
                const SizedBox(height: 12),
                if (!_qrMode)
                  Row(children: [
                    Expanded(child: AppButton(tr('التقاط صورة', 'Take photo'), icon: Icons.photo_camera_rounded, onPressed: () => _photo(ImageSource.camera))),
                    const SizedBox(width: 10),
                    AppButton(tr('المعرض', 'Photos'), kind: ButtonKind.secondary, expand: false, icon: Icons.photo_library_outlined, onPressed: () => _photo(ImageSource.gallery)),
                  ])
                else if (d != null)
                  AppButton(tr('متابعة وإكمال البيانات', 'Continue and fill in details'), icon: Icons.arrow_forward_rounded, onPressed: _continue)
                else if (_denied) ...[
                  AppButton(tr('اسمح بالكاميرا من الإعدادات', 'Allow the camera in Settings'), icon: Icons.settings_outlined, onPressed: () {
                    _toSettings = true;
                    Device.openAppSettings();
                  }),
                  const SizedBox(height: 10),
                  AppButton(tr('إدخال يدوي بدلًا من المسح', 'Enter manually instead'), kind: ButtonKind.outline, icon: Icons.edit_note_rounded, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.invoiceForm)),
                ] else if (_noCamera)
                  AppButton(tr('تجربة بالفاتورة التجريبية', 'Try the sample invoice'), icon: Icons.receipt_long_rounded, onPressed: _useDemo)
                else
                  AppButton(tr('إدخال يدوي بدلًا من المسح', 'Enter manually instead'), kind: ButtonKind.outline, icon: Icons.edit_note_rounded, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.invoiceForm)),
              ]),
            ),
          ),
        ),
      ]),
    ));
  }

  Widget _status(InvoiceDraft? d) {
    if (d != null) {
      final when = d.date == null ? '' : ' · ${fmtDate(d.date!)} · ${fmtTime(d.date!)}';
      return Row(children: [
        Container(width: 48, height: 48, decoration: BoxDecoration(color: AppColors.success50, shape: BoxShape.circle), child: const Icon(Icons.check_circle_rounded, color: AppColors.success500, size: 28)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('تم التعرف على الفاتورة', 'Invoice recognized'), style: AppText.title),
            Text('${d.store}$when', style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        Money(d.total ?? 0, size: 16),
        const SizedBox(width: 4),
        IconButton(onPressed: _retry, tooltip: tr('إعادة المسح', 'Scan again'), icon: Icon(Icons.refresh_rounded, color: AppColors.textTertiary)),
      ]);
    }
    final (icon, tone, title, sub) = _invalid
        ? (Icons.error_outline_rounded, Tone.danger, tr('هذا الرمز مو فاتورة ضريبية', 'This isn’t a tax invoice code'), tr('امسح رمز QR المطبوع أسفل الفاتورة', 'Scan the QR code printed at the bottom of the invoice'))
        : (Icons.qr_code_scanner_rounded, Tone.primary, tr('جاهز للمسح', 'Ready to scan'), tr('يقرأ رمز هيئة الزكاة والضريبة تلقائيًا', 'Reads ZATCA tax invoice codes automatically'));
    return Row(children: [
      Container(width: 48, height: 48, decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle), child: Icon(icon, color: tone.fg, size: 26)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.title), Text(sub, style: AppText.caption)])),
      if (_invalid) TextButton(onPressed: _retry, child: Text(tr('إعادة', 'Retry'))),
    ]);
  }

  Widget _mode(bool qr, IconData icon, String label) {
    final on = _qrMode == qr;
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: on,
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
      )),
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
          const Positioned.fill(child: CustomPaint(painter: CornersPainter())),
          if (found)
            Center(child: Container(width: 72, height: 72, decoration: const BoxDecoration(color: AppColors.success500, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, color: Colors.white, size: 44)))
          else
            AnimatedBuilder(
              animation: lineAnim,
              builder: (_, __) => Positioned(
                left: 16,
                right: 16,
                top: 16 + lineAnim.value * 204,
                child: const _ScanLine(),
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
        Text(tr('عالم التقنية', 'Tech World'), style: s(13, FontWeight.w700, const Color(0xFF1E1E1E))),
        Text(tr('فاتورة ضريبية مبسطة', 'Simplified tax invoice'), style: s(9, FontWeight.w500, const Color(0xFF555555))),
        Text(tr('الرقم الضريبي: 310122393500003', 'VAT no.: 310122393500003'), style: s(8, FontWeight.w400, const Color(0xFF666666))),
        const Divider(height: 10, color: Color(0xFFD9D5CB)),
        line(tr('شاشة ألعاب 27 بوصة', '27-inch gaming monitor'), '999.13'),
        line(tr('ضريبة القيمة المضافة 15%', 'VAT 15%'), '149.87'),
        const Divider(height: 10, color: Color(0xFFD9D5CB)),
        line(tr('الإجمالي', 'Total'), '1,149.00', true),
        const SizedBox(height: 6),
        SizedBox(
          width: 108,
          height: 108,
          child: Stack(children: [
            Center(child: QrImageView(data: DemoData.zatcaQr(), size: 88, padding: EdgeInsets.zero, backgroundColor: Colors.white)),
            const Positioned.fill(child: CustomPaint(painter: CornersPainter())),
            AnimatedBuilder(
              animation: lineAnim,
              builder: (_, __) => Positioned(
                left: 10,
                right: 10,
                top: 10 + lineAnim.value * 86,
                child: const _ScanLine(),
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

/// الخط الذهبي اللي يتحرك وقت المسح.
class _ScanLine extends StatelessWidget {
  const _ScanLine();
  @override
  Widget build(BuildContext context) => Container(
        height: 3,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2),
          gradient: LinearGradient(colors: [AppColors.gold500.withValues(alpha: 0), AppColors.gold500, AppColors.gold500.withValues(alpha: 0)]),
        ),
      );
}
