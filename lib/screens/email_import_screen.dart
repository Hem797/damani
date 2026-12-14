import 'package:flutter/material.dart';

import '../data/device.dart';
import '../data/email_import.dart';
import '../data/premium.dart';
import '../data/rate_limit.dart';
import '../data/store.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'flow_screens.dart';
import 'main_shell.dart' show EmptyState;

/// الميزة 5: استيراد فواتير المتاجر من الإيميل. ولا فاتورة تنحفظ بدون ما المستخدم يراجعها ويضغط «حفظ».
class EmailImportScreen extends StatefulWidget {
  const EmailImportScreen({super.key, this.source, this.gmailReady});

  /// للاختبارات: مصدر وهمي بدل Gmail.
  final EmailSource? source;
  final bool? gmailReady;

  @override
  State<EmailImportScreen> createState() => _EmailImportScreenState();
}

class _EmailImportScreenState extends State<EmailImportScreen> {
  List<EmailInvoice>? _found;
  final _saved = <String>{};
  bool _busy = false;

  bool get _gmailReady => widget.gmailReady ?? GmailConfig.configured;

  void _show(List<EmailMessage> emails) {
    final found = EmailInvoiceParser.parseAll(emails, existing: store.products);
    setState(() => _found = [...found, ...?_found?.where((o) => !found.any((n) => n.messageId == o.messageId))]);
    if (found.isEmpty) Device.toast(context, 'ما لقينا فواتير جديدة', icon: Icons.search_off_rounded);
  }

  Future<void> _searchGmail() async {
    try {
      Limits.emailImport.hit();
    } on RateLimited catch (e) {
      Device.toast(context, e.message, icon: Icons.timer_outlined);
      return;
    }
    setState(() => _busy = true);
    try {
      final emails = await (widget.source ?? GmailSource()).fetch();
      if (mounted) _show(emails);
    } on GmailCancelled {
      // المستخدم سكّر نافذة Google
    } on GmailNotConfigured {
      if (mounted) Device.toast(context, 'ربط Gmail مو مفعّل للحين', icon: Icons.info_outline_rounded);
    } catch (e) {
      debugPrint('EmailImport.gmail failed: ${e.runtimeType}');
      if (mounted) Device.toast(context, 'ما قدرنا نقرا الإيميل، تأكد من النت وجرّب مرة ثانية', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final r = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const PasteEmailSheet(),
    );
    if (r == null || !mounted) return;
    try {
      Limits.emailImport.hit();
    } on RateLimited catch (e) {
      Device.toast(context, e.message, icon: Icons.timer_outlined);
      return;
    }
    final (domain, text) = r;
    _show([EmailMessage(id: 'paste-${DateTime.now().microsecondsSinceEpoch}', from: 'orders@$domain', subject: '', body: text, date: DateTime.now())]);
  }

  Future<void> _review(EmailInvoice inv) async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => InvoiceFormScreen(draft: inv.toDraft(), returnOnSave: true)));
    if (id != null && mounted) {
      setState(() => _saved.add(inv.messageId));
      Device.toast(context, 'تم حفظ الفاتورة', icon: Icons.check_circle_outline_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Premium.canUse(Feature.emailImport)) {
      return const Scaffold(body: SafeArea(child: Column(children: [TopBar(title: 'من الإيميل'), Expanded(child: Center(child: EmptyState(icon: Icons.lock_outline_rounded, title: 'هذي الميزة غير متاحة')))])));
    }
    final found = _found;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const TopBar(title: 'من الإيميل', subtitle: 'نون · أمازون · جرير · إكسترا'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.verified_user_outlined, color: AppColors.primary700, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text('خصوصيتك أول', style: AppText.title)),
                    ]),
                    const SizedBox(height: 8),
                    for (final t in const [
                      'صلاحية قراءة فقط: ما نقدر نرسل أو نحذف أو نعدّل أي إيميل.',
                      'ندوّر في إيميلات هالمتاجر بس، وتنقرا على جوالك وما تنحفظ ولا ترتفع لأي مكان.',
                      'ولا فاتورة تنحفظ لحالها: تراجع كل وحدة وتضغط «حفظ» بنفسك.',
                      'بعد البحث نلغي الصلاحية، والمرة الجاية توافق من جديد.',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Padding(padding: const EdgeInsets.only(top: 7), child: Container(width: 5, height: 5, decoration: BoxDecoration(color: AppColors.primary600, shape: BoxShape.circle))),
                          const SizedBox(width: 8),
                          Expanded(child: Text(t, style: AppText.caption)),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                AppButton(_gmailReady ? 'اربط Gmail وابحث' : 'ربط Gmail (قريبًا)', icon: Icons.mail_outline_rounded, loading: _busy, onPressed: _busy || !_gmailReady ? null : _searchGmail),
                const SizedBox(height: 10),
                AppButton('الصق نص إيميل الفاتورة', kind: ButtonKind.outline, icon: Icons.content_paste_rounded, onPressed: _busy ? null : _paste),
                const SizedBox(height: 18),
                if (found != null) ...[
                  Text(found.isEmpty ? 'ما لقينا فواتير جديدة' : 'لقينا ${found.length == 1 ? 'فاتورة وحدة' : '${found.length} فواتير'} — راجع كل وحدة قبل الحفظ', style: AppText.title),
                  const SizedBox(height: 10),
                  for (final inv in found) _card(inv),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _card(EmailInvoice inv) {
    final saved = _saved.contains(inv.messageId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const ProductTile(icon: Icons.receipt_long_outlined, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(inv.name ?? 'منتج من ${inv.store}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title),
                Text([inv.store, fmtDate(inv.date), if (inv.orderNo != null) 'طلب ${inv.orderNo}'].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption),
              ]),
            ),
            const SizedBox(width: 8),
            if (inv.total != null) Money(inv.total!, size: 14),
          ]),
          const SizedBox(height: 10),
          if (saved)
            Row(children: [Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success500), const SizedBox(width: 6), Text('انحفظت', style: AppText.captionMedium.copyWith(color: AppColors.successText))])
          else
            Row(children: [
              Expanded(child: AppButton('راجع واحفظ', height: 42, icon: Icons.fact_check_outlined, onPressed: () => _review(inv))),
              const SizedBox(width: 8),
              AppButton('تجاهل', height: 42, expand: false, kind: ButtonKind.outline, onPressed: () => setState(() => _found = [...?_found]..remove(inv))),
            ]),
        ]),
      ),
    );
  }
}

/// لصق نص إيميل الفاتورة (يشتغل بدون ربط Gmail).
class PasteEmailSheet extends StatefulWidget {
  const PasteEmailSheet({super.key});
  static const maxChars = 20000;
  @override
  State<PasteEmailSheet> createState() => _PasteEmailSheetState();
}

class _PasteEmailSheetState extends State<PasteEmailSheet> {
  final _text = TextEditingController();
  String _domain = 'noon.com';
  static const _choices = [('noon.com', 'نون'), ('amazon.sa', 'أمازون'), ('jarir.com', 'جرير'), ('extra.com', 'إكسترا')];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('الصق نص الإيميل', style: AppText.h3),
              Text('انسخ إيميل تأكيد الطلب من تطبيق البريد والصقه هنا. النص ما ينحفظ.', style: AppText.caption),
              const SizedBox(height: 12),
              Text('من أي متجر؟', style: AppText.title),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (d, n) in _choices) SelectChip(n, selected: _domain == d, onTap: () => setState(() => _domain = d)),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                minLines: 5,
                maxLines: 9,
                maxLength: PasteEmailSheet.maxChars,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'مثال: رقم الطلب … الإجمالي 499 ر.س', counterText: ''),
                style: AppText.body,
              ),
              const SizedBox(height: 12),
              AppButton('ابحث عن الفاتورة', icon: Icons.search_rounded, onPressed: _text.text.trim().length < 10 ? null : () => Navigator.of(context).pop((_domain, _text.text))),
            ]),
          ),
        ),
      );
}
