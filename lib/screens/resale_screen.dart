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
    if (p.daysLeft < 0) return tr('الضمان منتهي', 'Warranty expired');
    final m = (p.daysLeft / 30.4).floor();
    return m >= 1 ? tr('باقي ${monthsWord(m)} ضمان', '${monthsWord(m)} of warranty left') : tr('باقي ${daysWord(p.daysLeft)} ضمان', '${daysWord(p.daysLeft)} of warranty left');
  }

  bool get hasWarranty => p.daysLeft >= 0;

  /// النص اللي يرافق الصورة في المشاركة (نفس المعلومات بس).
  String get text => [
        tr('للبيع: ${p.name}', 'For sale: ${p.name}'),
        if (askingPrice != null) tr('السعر: ${fmt(askingPrice!)} ر.س', 'Price: ${fmt(askingPrice!)} SAR'),
        if (note.isNotEmpty) note,
        tr('مشترى من ${p.store} بتاريخ ${fmtDate(p.purchased)}', 'Bought from ${p.store} on ${fmtDate(p.purchased)}'),
        if (showPaid) tr('سعر الشراء: ${fmt(p.price)} ر.س', 'Purchase price: ${fmt(p.price)} SAR'),
        hasWarranty ? tr('$warrantyLeft (لين ${fmtDate(p.ends)})', '$warrantyLeft (until ${fmtDate(p.ends)})') : warrantyLeft,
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
        final f = File('${tmp.path}/damani-sale-${DateTime.now().millisecondsSinceEpoch}.png');
        await f.writeAsBytes(bytes, flush: true);
        file = XFile(f.path, mimeType: 'image/png');
      }
      await SharePlus.instance.share(ShareParams(files: [file], text: info.text, sharePositionOrigin: origin));
    } catch (e) {
      debugPrint('Resale.share failed: ${e.runtimeType}');
      if (mounted) Device.toast(context, tr('ما قدرنا نجهز الصورة، جرّب مرة ثانية', 'We couldn’t create the image. Please try again.'), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
      await Device.cleanTemp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = store.byId(widget.productId);
    if (p == null || !Premium.canUse(Feature.resalePage)) {
      return Scaffold(
        body: SafeArea(child: Column(children: [TopBar(title: tr('اعرضه للبيع', 'Sell it')), Expanded(child: Center(child: EmptyState(icon: Icons.search_off_rounded, title: p == null ? tr('ما لقينا هذي الفاتورة', 'We couldn’t find this invoice') : tr('هذي الميزة غير متاحة', 'This feature isn’t available'))))])),
      );
    }
    final info = ResaleInfo(p, askingPrice: _asking, note: cleanText(_note.text, max: ResaleInfo.maxNote), showPaid: _showPaid);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('اعرضه للبيع', 'Sell it'), subtitle: tr('صورة نظيفة بدون بياناتك الشخصية', 'A clean image without your personal details')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Center(child: RepaintBoundary(key: _cardKey, child: ResaleCard(info: info))),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('سعر البيع (اختياري)', 'Asking price (optional)'), style: AppText.title),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: const [DecimalDigitsFormatter()],
                      maxLength: 10,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(hintText: tr('مثال: 650', 'e.g. 650'), suffixText: tr('ر.س', 'SAR'), counterText: ''),
                      style: AppText.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    Text(tr('ملاحظة (اختياري)', 'Note (optional)'), style: AppText.title),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _note,
                      maxLength: ResaleInfo.maxNote,
                      inputFormatters: const [LatinDigitsFormatter()],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(hintText: tr('مثال: نظيف ومعه كرتونه', 'e.g. Like new, with original box'), counterText: ''),
                      style: AppText.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _showPaid,
                      onChanged: (v) => setState(() => _showPaid = v),
                      title: Text(tr('إظهار سعر الشراء', 'Show purchase price'), style: AppText.bodyMedium),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.verified_user_outlined, size: 18, color: AppColors.primary700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('الصورة ما فيها رقم الفاتورة ولا الرقم الضريبي ولا الرقم التسلسلي ولا اسمك. وقبل البيع تأكد من المتجر إن الضمان ينتقل للمشتري.', 'The image doesn’t include the invoice number, VAT number, serial number or your name. Before selling, check with the store that the warranty transfers to the buyer.'),
                      style: AppText.caption,
                    ),
                  ),
                ]),
              ],
            ),
          ),
          BottomActionBar(child: AppButton(tr('مشاركة الصورة', 'Share image'), icon: Icons.ios_share_rounded, loading: _busy, onPressed: _busy ? null : () => _share(info))),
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
                Text(tr('للبيع', 'For sale'), style: s(12, w: FontWeight.w700, c: _brand)),
                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: s(19, w: FontWeight.w700)),
                Text(label(p.category), style: s(12, c: _muted)),
              ]),
            ),
          ]),
          if (info.askingPrice != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(gradient: AppColors.buttonGradient, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Text(tr('السعر', 'Price'), style: s(13, c: Colors.white)),
                const Spacer(),
                Text(tr('${fmt(info.askingPrice!)} ر.س', '${fmt(info.askingPrice!)} SAR'), style: s(22, w: FontWeight.w700, c: Colors.white)),
              ]),
            ),
          ],
          if (info.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(info.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: s(14, w: FontWeight.w600)),
          ],
          const SizedBox(height: 10),
          const Divider(color: Color(0xFFE3ECEA), height: 12),
          row(Icons.storefront_outlined, tr('المتجر', 'Store'), p.store),
          row(Icons.event_outlined, tr('تاريخ الشراء', 'Purchase date'), fmtDate(p.purchased)),
          if (info.showPaid) row(Icons.payments_outlined, tr('سعر الشراء', 'Purchase price'), tr('${fmt(p.price)} ر.س', '${fmt(p.price)} SAR')),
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
                  if (info.hasWarranty) Text(tr('ينتهي ${fmtDate(p.ends)}', 'Ends ${fmtDate(p.ends)}'), style: s(12, c: _muted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Text(tr('من بيانات فاتورة الشراء · تطبيق ضماني', 'Based on the purchase invoice · Damani app'), textAlign: TextAlign.center, style: s(11, c: _muted)),
        ]),
      ),
    );
  }
}
