import 'package:flutter/material.dart';

import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

// ─────────────────────────────── تسجيل الدخول ───────────────────────────────

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController(text: _pretty(store.phone));

  static String _pretty(String d) => d.length == 9 ? '${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5)}' : d;
  String get _digits => _phone.text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(966|0)'), '');
  bool get _valid => _digits.length == 9 && _digits.startsWith('5');

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height),
          child: IntrinsicHeight(
            child: Column(children: [
              Container(
                height: 300,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(36))),
                child: Stack(children: [
                  PositionedDirectional(end: -70, top: -60, child: _circle(240, 0.06)),
                  PositionedDirectional(start: -70, bottom: -50, child: _circle(180, 0.05)),
                  Padding(
                    padding: EdgeInsets.only(top: top + 38),
                    child: Center(
                      child: Column(children: [
                        Container(
                          width: 84,
                          height: 84,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(26), border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5)),
                          child: const ShieldLogo(size: 58, white: true),
                        ),
                        const SizedBox(height: 10),
                        Text('ضماني', style: AppText.h1.copyWith(fontSize: 28, height: 1.4, color: Colors.white)),
                        const SizedBox(height: 10),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          _trust(Icons.lock_rounded, 'بياناتك مشفّرة'),
                          const SizedBox(width: 8),
                          _trust(Icons.cloud_done_rounded, 'نسخ احتياطي'),
                        ]),
                      ]),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('أهلًا بك', style: AppText.h1),
                  Text('سجّل دخولك برقم جوالك للمتابعة', style: AppText.body.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: 18),
                  Text('رقم الجوال', style: AppText.captionMedium),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Container(
                      height: 54,
                      padding: const EdgeInsets.fromLTRB(6, 0, 14, 0),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.primary500, width: 1.5)),
                      child: Row(children: [
                        Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(10)),
                          child: Row(children: [Text('+966', style: AppText.title.copyWith(fontSize: 14)), const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textSecondary)]),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            onChanged: (_) => setState(() {}),
                            style: AppText.title.copyWith(fontSize: 16, letterSpacing: 0.5),
                            decoration: const InputDecoration(border: InputBorder.none, hintText: '5X XXX XXXX', isDense: true),
                          ),
                        ),
                        if (_valid) const Icon(Icons.check_circle_rounded, color: AppColors.success500, size: 22),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 18),
                  AppButton('إرسال رمز التحقق', onPressed: _valid ? () => Navigator.of(context).pushNamed(Routes.otp, arguments: _digits) : null),
                  const SizedBox(height: 18),
                  Row(children: [
                    const Expanded(child: Divider(color: Color(0xFFD3DBD8))),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('أو', style: AppText.caption.copyWith(color: AppColors.textTertiary))),
                    const Expanded(child: Divider(color: Color(0xFFD3DBD8))),
                  ]),
                  const SizedBox(height: 18),
                  AppButton('المتابعة كزائر', kind: ButtonKind.outline, icon: Icons.person_outline_rounded, onPressed: () {
                    store.loginAsGuest();
                    Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false);
                  }),
                ]),
              ),
              const Spacer(),
              Padding(
                padding: EdgeInsets.fromLTRB(30, 16, 30, 16 + MediaQuery.paddingOf(context).bottom),
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'بالمتابعة، أنت توافق على '),
                    TextSpan(text: 'الشروط والأحكام', style: AppText.caption.copyWith(color: AppColors.primary600, fontWeight: FontWeight.w600)),
                    const TextSpan(text: ' و'),
                    TextSpan(text: 'سياسة الخصوصية', style: AppText.caption.copyWith(color: AppColors.primary600, fontWeight: FontWeight.w600)),
                  ]),
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: AppColors.textTertiary, height: 19 / 12),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _circle(double s, double a) => Container(width: s, height: s, decoration: BoxDecoration(color: Colors.white.withValues(alpha: a), shape: BoxShape.circle));

  Widget _trust(IconData i, String t) => Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [Icon(i, size: 14, color: Colors.white), const SizedBox(width: 5), Text(t, style: AppText.label.copyWith(fontWeight: FontWeight.w500, color: Colors.white))]),
      );
}

// ─────────────────────────────── رمز التحقق ───────────────────────────────

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, this.phone = ''});
  final String phone;
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  String _code = '';
  int _seconds = 60;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  Future<void> _tick() async {
    while (mounted && _seconds > 0) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (mounted) setState(() => _seconds--);
    }
  }

  void _press(String k) {
    setState(() {
      if (k == '⌫') {
        if (_code.isNotEmpty) _code = _code.substring(0, _code.length - 1);
      } else if (k.isNotEmpty && _code.length < 4) {
        _code += k;
      }
    });
    if (_code.length == 4) Future<void>.delayed(const Duration(milliseconds: 250), () => mounted ? _confirm() : null);
  }

  bool _busy = false;

  /// نسخة المشروع: أي رمز من 4 أرقام يقبل (الربط مع خدمة رسائل SMS في مرحلة لاحقة).
  Future<void> _confirm() async {
    if (_busy) return;
    _busy = true;
    var name = store.userName;
    if (name.isEmpty || name == 'ضيف') name = await _askName() ?? '';
    if (!mounted) return;
    store.login(phone: widget.phone, name: name);
    Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false);
  }

  Future<String?> _askName() {
    final c = TextEditingController();
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.paddingOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('وش نناديك؟', style: AppText.h2),
          Text('اسمك يظهر في الرئيسية وفي طلبات الضمان', style: AppText.caption),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            style: AppText.bodyMedium,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
            decoration: InputDecoration(
              hintText: 'مثال: عبدالله الشهري',
              filled: true,
              fillColor: AppColors.bg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),
          AppButton('متابعة', onPressed: () => Navigator.of(ctx).pop(c.text)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const subs = {'2': 'ABC', '3': 'DEF', '4': 'GHI', '5': 'JKL', '6': 'MNO', '7': 'PQRS', '8': 'TUV', '9': 'WXYZ'};
    const rows = [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['', '0', '⌫']];
    final mm = '00:${_seconds.toString().padLeft(2, '0')}';
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const TopBar(title: ''),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(20)),
                  child: const Icon(Icons.sms_rounded, size: 32, color: AppColors.primary600),
                ),
                const SizedBox(height: 16),
                Text('أدخل رمز التحقق', style: AppText.h1),
                Text('أرسلنا رمزًا من 4 أرقام إلى رقم جوالك (أي 4 أرقام في نسخة المشروع)', style: AppText.body.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                Row(children: [
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
                    child: PhoneText(widget.phone.length == 9 ? '+966 ${widget.phone.substring(0, 2)} ${widget.phone.substring(2, 5)} ${widget.phone.substring(5)}' : '+966', style: AppText.title.copyWith(fontSize: 14)),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    child: Row(children: [const Icon(Icons.edit_outlined, size: 16, color: AppColors.primary600), const SizedBox(width: 4), Text('تعديل', style: AppText.captionMedium.copyWith(color: AppColors.primary600))]),
                  ),
                ]),
                const SizedBox(height: 22),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    for (var i = 0; i < 4; i++) _box(i < _code.length ? _code[i] : '', i == _code.length || (i == 3 && _code.length == 4)),
                  ]),
                ),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.timer_outlined, size: 18, color: AppColors.textTertiary),
                  const SizedBox(width: 6),
                  if (_seconds > 0)
                    Text.rich(TextSpan(children: [const TextSpan(text: 'إعادة الإرسال بعد '), TextSpan(text: mm, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary600))]), style: AppText.caption.copyWith(fontSize: 13))
                  else
                    TextButton(
                      onPressed: () {
                        setState(() => _seconds = 60);
                        _tick();
                      },
                      child: Text('إعادة إرسال الرمز', style: AppText.captionMedium.copyWith(color: AppColors.primary600)),
                    ),
                ]),
              ]),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 14), child: AppButton('تأكيد والدخول', onPressed: _code.length == 4 ? _confirm : null)),
          Container(
            color: const Color(0xFFE3E8E6),
            padding: EdgeInsets.fromLTRB(6, 8, 6, 8 + MediaQuery.paddingOf(context).bottom),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(children: [
                      for (final k in r) ...[
                        Expanded(child: _key(k, subs[k])),
                        if (k != r.last) const SizedBox(width: 6),
                      ],
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _box(String d, bool focus) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 62,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: focus ? AppColors.primary600 : AppColors.primary200, width: focus ? 2 : 1.5),
          boxShadow: focus ? const [BoxShadow(color: Color(0x4713957E), blurRadius: 14, offset: Offset(0, 4))] : null,
        ),
        child: Text(d, style: AppText.h1.copyWith(fontSize: 26)),
      );

  Widget _key(String k, String? sub) {
    final plain = k == '⌫' || k.isEmpty;
    return Material(
      color: plain ? Colors.transparent : Colors.white,
      borderRadius: BorderRadius.circular(10),
      elevation: plain ? 0 : 0.6,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: k.isEmpty ? null : () => _press(k),
        child: SizedBox(
          height: 48,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (k == '⌫') const Icon(Icons.backspace_outlined, size: 22) else Text(k, style: AppText.h2.copyWith(fontSize: 22, fontWeight: FontWeight.w500, height: 1.15)),
            if (sub != null) Text(sub, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, letterSpacing: 1, color: AppColors.textTertiary)),
          ]),
        ),
      ),
    );
  }
}
