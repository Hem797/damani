import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/device.dart';
import '../data/premium.dart';
import '../data/store.dart';
import '../data/text_clean.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'main_shell.dart' show EmptyState;

/// الميزة 4: «اعرضه للبيع» — صورة نظيفة للمنتج تنشرها في حراج أو واتساب.
///
/// فيها بس: اسم المنتج، الفئة، المتجر، تاريخ الشراء، سعر الشراء (اختياري)، سعر البيع (اختياري)، والضمان المتبقي.
/// وما فيها أبد: رقم الفاتورة، الرقم الضريبي، الرقم التسلسلي، صورة الفاتورة، اسمك أو إيميلك.
class ResaleInfo {
  const ResaleInfo(this.p, {this.askingPrice, this.note = '', this.showPaid = true});
  final Product p;
  final double? askingPrice;
  final String note;
  final bool showPaid;

  static const maxPrice = 10000000.0;
  static const maxNote = 60;

  String get warrantyLeft {
    if (p.daysLeft < 0) return 'الضمان منتهي';
    final m = (p.daysLeft / 30.4).floor();
    return m >= 1 ? 'باقي ${monthsWord(m)} ضمان' : 'باقي ${daysWord(p.daysLeft)} ضمان';
  }

  bool get hasWarranty => p.daysLeft >= 0;

  /// النص اللي يرافق الصورة في المشاركة (نفس المعلومات بس).
  String get text => [
        'للبيع: ${p.name}',
        if (askingPrice != null) 'السعر: ${fmt(askingPrice!)} ر.س',
        if (note.isNotEmpty) note,
        'مشترى من ${p.store} بتاريخ ${fmtDate(p.purchased)}',
        if (showPaid) 'سعر الشراء: ${fmt(p.price)} ر.س',
        hasWarranty ? '$warrantyLeft (لين ${fmtDate(p.ends)})' : warrantyLeft,
      ].join('\n');
}

class ResaleScreenCapture {
  ResaleScreenCapture._();

  /// يحوّل البطاقة لصورة PNG (بدقة ×3 عشان تطلع واضحة في الإعلان).
  static Future<Uint8List> capture(GlobalKey key) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}

class ResaleScreen extends StatefulWidget {
  const ResaleScreen({super.key, required this.productId});
  final String productId;
  @override
  State<ResaleScreen> createState() => _ResaleScreenState();
}

class _ResaleScreenState extends State<ResaleScreen> {
  final _cardKey = GlobalKey();
  final _price = TextEditingController();
  final _note = TextEditingController();
  bool _showPaid = true;
  bool _busy = false;

  @override
  void dispose() {
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  double? get _asking {
    final v = double.tryParse(toLatinDigits(_price.text).replaceAll(',', '').trim());
    return v == null || v <= 0 || v > ResaleInfo.maxPrice ? null : v;
  }

  Future<void> _share(ResaleInfo info) async {
    setState(() => _busy = true);
    try {
      final bytes = await ResaleScreenCapture.capture(_cardKey);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      XFile file;
      if (kIsWeb) {
        file = XFile.fromData(bytes, mimeType: 'image/png', name: 'damani-sale.png');
      } else {
        final tmp = await getTemporaryDirectory();
        for (final old in tmp.listSync().whereType<File>()) {
          if (old.uri.pathSegments.last.startsWith('damani-sale-')) old.deleteSync();
        }
        final f = File('${tmp.path}/damani-sale-${DateTime.now().millisecondsSinceEpoch}.png');
        await f.writeAsBytes(bytes, flush: true);
        file = XFile(f.path, mimeType: 'image/png');
      }
      await SharePlus.instance.share(ShareParams(files: [file], text: info.text, sharePositionOrigin: origin));
    } catch (e) {
      debugPrint('Resale.share failed: ${e.runtimeType}');
      if (mounted) Device.toast(context, 'ما قدرنا نجهز الصورة، جرّب مرة ثانية', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = store.byId(widget.productId);
    if (p == null || !Premium.canUse(Feature.resalePage)) {
      return Scaffold(
        body: SafeArea(child: Column(children: [const TopBar(title: 'اعرضه للبيع'), Expanded(child: Center(child: EmptyState(icon: Icons.search_off_rounded, title: p == null ? 'ما لقينا هذي الفاتورة' : 'هذي الميزة غير متاحة')))])),
      );
    }
    final info = ResaleInfo(p, askingPrice: _asking, note: cleanText(_note.text, max: ResaleInfo.maxNote), showPaid: _showPaid);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const TopBar(title: 'اعرضه للبيع', subtitle: 'صورة نظيفة بدون بياناتك الشخصية'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Center(child: RepaintBoundary(key: _cardKey, child: ResaleCard(info: info))),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('سعر البيع (اختياري)', style: AppText.title),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: const [DecimalDigitsFormatter()],
                      maxLength: 10,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(hintText: 'مثال: 650', suffixText: 'ر.س', counterText: ''),
                      style: AppText.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    Text('ملاحظة (اختياري)', style: AppText.title),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _note,
                      maxLength: ResaleInfo.maxNote,
                      inputFormatters: const [LatinDigitsFormatter()],
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(hintText: 'مثال: نظيف ومعه كرتونه', counterText: ''),
                      style: AppText.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _showPaid,
                      onChanged: (v) => setState(() => _showPaid = v),
                      title: Text('إظهار سعر الشراء', style: AppText.bodyMedium),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.verified_user_outlined, size: 18, color: AppColors.primary700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الصورة ما فيها رقم الفاتورة ولا الرقم الضريبي ولا الرقم التسلسلي ولا اسمك. وقبل البيع تأكد من المتجر إن الضمان ينتقل للمشتري.',
                      style: AppText.caption,
                    ),
                  ),
                ]),
              ],
            ),
          ),
          BottomActionBar(child: AppButton('مشاركة الصورة', icon: Icons.ios_share_rounded, loading: _busy, onPressed: _busy ? null : () => _share(info))),
        ]),
      ),
    );
  }
}

/// بطاقة البيع نفسها. ألوانها ثابتة (فاتحة) عشان الصورة تطلع نفسها حتى لو التطبيق على الوضع الليلي.
class ResaleCard extends StatelessWidget {
  const ResaleCard({super.key, required this.info});
  final ResaleInfo info;

  static const _ink = Color(0xFF12302A);
  static const _muted = Color(0xFF5B6B67);
  static const _brand = Color(0xFF0C7A68);
  static const _soft = Color(0xFFECF8F5);
  static const _warn = Color(0xFFB45309);
  static const _warnSoft = Color(0xFFFEF3E2);

  @override
  Widget build(BuildContext context) {
    final p = info.p;
    TextStyle s(double size, {FontWeight w = FontWeight.w500, Color c = _ink}) => TextStyle(fontFamily: AppText.title.fontFamily, fontSize: size, fontWeight: w, color: c, height: 1.35);
    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(icon, size: 18, color: _brand),
            const SizedBox(width: 8),
            Text(label, style: s(13, c: _muted)),
            const SizedBox(width: 8),
            Expanded(child: Text(value, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: s(14, w: FontWeight.w600))),
          ]),
        );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFE3ECEA))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: _soft, borderRadius: BorderRadius.circular(16)),
              child: Icon(p.icon, color: _brand, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('للبيع', style: s(12, w: FontWeight.w700, c: _brand)),
                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: s(19, w: FontWeight.w700)),
                Text(p.category, style: s(12, c: _muted)),
              ]),
            ),
          ]),
          if (info.askingPrice != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(gradient: AppColors.buttonGradient, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Text('السعر', style: s(13, c: Colors.white)),
                const Spacer(),
                Text('${fmt(info.askingPrice!)} ر.س', style: s(22, w: FontWeight.w700, c: Colors.white)),
              ]),
            ),
          ],
          if (info.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(info.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: s(14, w: FontWeight.w600)),
          ],
          const SizedBox(height: 10),
          const Divider(color: Color(0xFFE3ECEA), height: 12),
          row(Icons.storefront_outlined, 'المتجر', p.store),
          row(Icons.event_outlined, 'تاريخ الشراء', fmtDate(p.purchased)),
          if (info.showPaid) row(Icons.payments_outlined, 'سعر الشراء', '${fmt(p.price)} ر.س'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(color: info.hasWarranty ? _soft : _warnSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(info.hasWarranty ? Icons.verified_outlined : Icons.gpp_maybe_outlined, size: 20, color: info.hasWarranty ? _brand : _warn),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(info.warrantyLeft, style: s(14, w: FontWeight.w700, c: info.hasWarranty ? _brand : _warn)),
                  if (info.hasWarranty) Text('ينتهي ${fmtDate(p.ends)}', style: s(12, c: _muted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Text('من بيانات فاتورة الشراء · تطبيق ضماني', textAlign: TextAlign.center, style: s(11, c: _muted)),
        ]),
      ),
    );
  }
}
