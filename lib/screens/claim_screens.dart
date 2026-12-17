import 'dart:async';

import 'package:flutter/material.dart';

import '../data/cloud.dart';
import '../data/device.dart';
import '../data/rate_limit.dart';
import '../data/store.dart';
import '../data/text_clean.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'missing_invoice.dart';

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
    final b = StringBuffer(tr('السلام عليكم، أرغب بطلب صيانة/ضمان للمنتج التالي:\n\n', 'Hello, I’d like to request a repair under warranty for this product:\n\n'))
      ..writeln(tr('المنتج: ${p.name}', 'Product: ${p.name}'))
      ..writeln(tr('المتجر: ${p.store}', 'Store: ${p.store}'))
      ..writeln(tr('تاريخ الشراء: ${fmtDate(p.purchased)}', 'Purchase date: ${fmtDate(p.purchased)}'))
      ..writeln(tr('المبلغ: ${fmt(p.price, 2)} ر.س', 'Amount: ${fmt(p.price, 2)} SAR'));
    if (p.invoiceNo != null) b.writeln(tr('رقم الفاتورة: ${p.invoiceNo}', 'Invoice number: ${p.invoiceNo}'));
    if (p.serial != null) b.writeln(tr('الرقم التسلسلي: ${p.serial}', 'Serial number: ${p.serial}'));
    b
      ..writeln(tr('ينتهي الضمان: ${fmtDate(p.ends)}${p.status == WarrantyStatus.expired ? ' (منتهي)' : ' (ساري)'}', 'Warranty ends: ${fmtDate(p.ends)}${p.status == WarrantyStatus.expired ? ' (expired)' : ' (active)'}'))
      ..writeln()
      ..writeln(tr('المشكلة: ${_issues[_issue]}', 'Problem: ${label(_issues[_issue])}'));
    final desc = cleanMultiline(_desc.text, max: TextLimits.description);
    if (desc.isNotEmpty) b.writeln(tr('الوصف: $desc', 'Description: $desc'));
    if (_images.isNotEmpty) b.writeln(tr('مرفق ${_images.length} صورة للمشكلة.', '${nEn(_images.length, 'photo')} of the problem attached.'));
    b
      ..writeln()
      ..write(tr('— أُرسل عبر تطبيق ضماني', '— Sent from the Damani app'));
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
        if (!await Device.whatsapp(text) && mounted) await Device.copy(context, text, message: tr('ما قدرنا نفتح واتساب — نسخنا الطلب لك', 'We couldn’t open WhatsApp, so we copied the request for you'));
      case 1:
        if (!await Device.email(subject: tr('طلب صيانة: ${p.name}', 'Repair request: ${p.name}'), body: text) && mounted) await Device.copy(context, text, message: tr('ما قدرنا نفتح البريد — نسخنا الطلب لك', 'We couldn’t open your email app, so we copied the request for you'));
      default:
        if (mounted) await Device.copy(context, text, message: tr('تم نسخ الطلب — الصقه في محادثة المتجر', 'Request copied — paste it in your chat with the store'));
    }
    store.addClaim(c);
    unawaited(Cloud.instance.saveNow());
    nav.pushReplacementNamed(Routes.tracking, arguments: c.id);
  }

  @override
  Widget build(BuildContext context) {
    final p = store.byId(widget.productId);
    if (p == null) return const MissingInvoice();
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
          // ثلاث خطوات في سطر واحد: نكبّر مع إعداد الجوال لين حد يوسع الأسماء الطويلة
          Text(l, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1), style: AppText.label.copyWith(fontSize: 12)),
        ]);
    Widget link(bool on) => Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 6), color: on ? AppColors.primary600 : AppColors.border));
    Widget via(int i, IconData icon, String l) {
      final on = _via == i;
      return Expanded(
        child: Semantics(
          container: true,
          button: true,
          selected: on,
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
        )),
      );
    }

    final (statusText, statusColor) = switch (p.status) {
      WarrantyStatus.active => (tr('الضمان ساري · باقي ${daysWord(p.daysLeft)}', 'Warranty active · ${daysWord(p.daysLeft)} left'), AppColors.success500),
      WarrantyStatus.expiring => (tr('الضمان ساري · باقي ${daysWord(p.daysLeft)} فقط', 'Warranty active · only ${daysWord(p.daysLeft)} left'), AppColors.warningText),
      WarrantyStatus.expired => (tr('الضمان منتهي — غالبًا الصيانة بمقابل', 'Warranty expired — repairs will usually cost extra'), AppColors.danger500),
    };
    final included = [tr('الفاتورة', 'Invoice'), if (p.warrantyImage != null) tr('بطاقة الضمان', 'Warranty card'), tr('بيانات المنتج', 'Product details'), if (hasDetails) tr('وصف المشكلة', 'Problem description')];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('طلب ضمان', 'Warranty request'), subtitle: p.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(children: [step(1, tr('المشكلة', 'Problem'), true), link(hasDetails), step(2, tr('المرفقات', 'Attachments'), hasDetails), link(false), step(3, tr('الإرسال', 'Send'), false)]),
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
                    Text(tr('ما المشكلة في الجهاز؟', 'What’s wrong with the device?'), style: AppText.title),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      for (var i = 0; i < _issues.length; i++) SelectChip(label(_issues[i]), height: 34, selected: _issue == i, icon: _issue == i ? Icons.check_rounded : null, onTap: () => setState(() => _issue = i)),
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
                          decoration: InputDecoration(border: InputBorder.none, isDense: true, counterText: '', hintText: tr('اكتب وصفًا مختصرًا: متى بدأت المشكلة؟ وكيف تظهر؟', 'Describe it briefly: when did it start, and what happens?'), hintStyle: AppText.body.copyWith(color: AppColors.textTertiary)),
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
                              Semantics(button: true, label: tr('صورة المشكلة، اضغط للتكبير', 'Photo of the problem, tap to enlarge'), child: GestureDetector(onTap: () => showImageViewer(context, img), child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 78, height: 78, child: AttachmentImage(img))))),
                              PositionedDirectional(
                                top: 0,
                                end: 0,
                                child: Semantics(
                                  container: true,
                                  button: true,
                                  label: tr('حذف الصورة', 'Remove photo'),
                                  child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(() => _images.remove(img)),
                                  child: Container(width: minTap, height: minTap, alignment: AlignmentDirectional.topEnd, padding: const EdgeInsets.all(4), child: Container(width: 22, height: 22, decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.6), shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 14, color: Colors.white))),
                                )),
                              ),
                            ]),
                          ),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () async {
                            final path = await Device.pickImageWithSheet(context, title: tr('صورة للمشكلة', 'Photo of the problem'));
                            if (path != null) setState(() => _images.add(path));
                          },
                          child: Container(
                            width: 96,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.primary300, width: 1.5)),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(Icons.add_a_photo_outlined, color: AppColors.primary600),
                              const SizedBox(height: 4),
                              Text(tr('إضافة صورة', 'Add photo'), style: AppText.label.copyWith(fontSize: 10, color: AppColors.primary600)),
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
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('رسالة الطلب جاهزة', 'Your request is ready'), style: AppText.title), Text(tr('فيها كل بيانات الفاتورة والضمان', 'It includes all the invoice and warranty details'), style: AppText.caption)])),
                      CircleIconButton(
                        Icons.visibility_outlined,
                        label: tr('معاينة الطلب', 'Preview request'),
                        size: 44,
                        iconSize: 20,
                        bg: AppColors.bg,
                        bordered: false,
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppColors.surface,
                            title: Text(tr('معاينة الطلب', 'Request preview'), style: AppText.h3),
                            content: SingleChildScrollView(child: Text(_message(p), style: AppText.body.copyWith(height: 1.7))),
                            actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('تمام', 'OK')))],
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
                Text(tr('إرسال عبر', 'Send via'), style: AppText.title),
                const SizedBox(height: 10),
                Row(children: [via(0, Icons.chat_rounded, label(_vias[0])), const SizedBox(width: 8), via(1, Icons.mail_outline_rounded, label(_vias[1])), const SizedBox(width: 8), via(2, Icons.content_copy_rounded, label(_vias[2]))]),
              ],
            ),
          ),
          BottomActionBar(child: AppButton(tr('إرسال الطلب للمتجر', 'Send request to store'), icon: Icons.send_rounded, onPressed: () => _send(p))),
        ]),
      ),
    );
  }
}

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
            TopBar(title: tr('متابعة الطلب', 'Track request'), onBack: home),
            Expanded(child: Center(child: EmptyState(icon: Icons.build_circle_outlined, title: tr('ما عندك طلبات صيانة', 'No repair requests'), sub: tr('افتح أي منتج واضغط «طلب صيانة»', 'Open any product and tap “Request repair”')))),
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

    final hints = ['${relativeDay(c.createdAt)} · ${fmtTime(c.createdAt)}', tr('عادة خلال 24 ساعة', 'Usually within 24 hours'), tr('سلّم الجهاز لمركز الصيانة', 'Hand the device in to the service center'), tr('المدة تختلف حسب العطل', 'Timing depends on the fault'), tr('استلم جهازك وتأكد منه', 'Collect your device and check it')];
    final inTime = dateOnly(c.createdAt).isBefore(p.ends) || dateOnly(c.createdAt) == p.ends;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('متابعة الطلب', 'Track request'), subtitle: tr('رقم الطلب: ${c.number}', 'Request no.: ${c.number}'), onBack: home),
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
                    Text(c.done ? tr('تم إصلاح جهازك 🎉', 'Your device is fixed 🎉') : tr('تم إرسال طلبك للمتجر', 'Your request was sent to the store'), style: AppText.h2.copyWith(color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      c.done ? tr('نتمنى إن ${p.name} رجع أحسن من قبل.', 'We hope your ${p.name} is better than before.') : tr('أرسلت ملف الضمان عبر ${c.via} إلى ${p.store}. حدّث الحالة هنا أول ما يردّون عليك.', 'You sent the warranty file to ${p.store} via ${label(c.via)}. Update the status here once they reply.'),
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
                        Text(tr('حالة الطلب', 'Request status'), style: AppText.title),
                        const Spacer(),
                        StatusBadge(status: c.done ? WarrantyStatus.active : WarrantyStatus.expiring, label: c.done ? tr('مكتمل', 'Completed') : claimStages[c.stage]),
                      ]),
                    ),
                    for (var i = 0; i < claimStages.length; i++)
                      st(claimStages[i], i <= c.stage || i == c.stage + 1 ? hints[i] : null, c.done ? 0 : (i < c.stage ? 0 : i == c.stage ? 1 : 2), last: i == claimStages.length - 1),
                    if (!c.done) ...[
                      const SizedBox(height: 12),
                      AppButton(tr('تحديث الحالة: ${claimStages[c.stage + 1]}', 'Update status: ${claimStages[c.stage + 1]}'), kind: ButtonKind.secondary, icon: Icons.update_rounded, height: 46, onPressed: () => store.advanceClaim(c.id)),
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
                        Text(inTime ? tr('طلبك محفوظ كإثبات', 'Your request is saved as proof') : tr('الطلب بعد انتهاء الضمان', 'Requested after the warranty ended'), style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary800)),
                        Text(
                          inTime
                              ? tr('سجلنا تاريخ المطالبة (${fmtDate(c.createdAt)}) قبل انتهاء الضمان (${fmtDate(p.ends)})، فحقك محفوظ حتى لو تأخر رد المتجر.', 'We recorded your claim date (${fmtDate(c.createdAt)}) before the warranty ended (${fmtDate(p.ends)}), so your claim stands even if the store replies late.')
                              : tr('انتهى الضمان في ${fmtDate(p.ends)}، فالصيانة غالبًا بمقابل. اسأل المتجر عن التكلفة قبل التسليم.', 'The warranty ended on ${fmtDate(p.ends)}, so the repair will usually cost extra. Ask the store about the price before handing the device in.'),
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
              Expanded(child: AppButton(tr('العودة للرئيسية', 'Back to Home'), onPressed: home)),
              const SizedBox(width: 10),
              AppButton(tr('التفاصيل', 'Details'), kind: ButtonKind.secondary, expand: false, onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.details, arguments: p.id)),
            ]),
          ),
        ]),
      ),
    );
  }
}
