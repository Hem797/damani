import 'package:flutter/material.dart';

import '../data/cloud.dart';
import '../data/device.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../data/text_clean.dart';
import '../widgets/ui.dart';

// ─────────────────────────────── تسجيل الدخول ───────────────────────────────

/// الدخول بالإيميل وكلمة المرور (حساب حقيقي في Firebase) أو البدء بدون حساب.
/// إذا Firebase مو مربوط، تظهر خانة الاسم فقط والبيانات تنحفظ على الجوال.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(text: store.userName == 'ضيف' ? '' : store.userName);
  final _email = TextEditingController(text: store.email);
  final _password = TextEditingController();
  bool _signup = false;
  bool _hide = true;
  bool _busy = false;

  /// لمعاينة شكل شاشة الحساب بدون Firebase: --dart-define=DAMANI_PREVIEW_CLOUD=true
  static const _preview = bool.fromEnvironment('DAMANI_PREVIEW_CLOUD');
  bool get _cloud => Cloud.instance.enabled || _preview;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _goHome() => Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false);

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return; // زر «تم» في لوحة المفاتيح ما يرسل الطلب مرتين
    FocusScope.of(context).unfocus();
    if (!_cloud) {
      store.login(email: '', name: _name.text);
      _goHome();
      return;
    }
    setState(() => _busy = true);
    try {
      if (_signup) {
        await Cloud.instance.signUp(_name.text, _email.text, _password.text);
      } else {
        await Cloud.instance.signIn(_email.text, _password.text);
      }
      if (!mounted) return;
      if (_signup) Device.toast(context, 'أرسلنا لك رابط تأكيد على إيميلك — اضغطه عشان تشتغل نسخة الصور');
      _goHome();
    } catch (e) {
      if (mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!_emailOk(email)) {
      Device.toast(context, 'اكتب إيميلك أول، وبعدين اضغط «نسيت كلمة المرور»', icon: Icons.info_outline_rounded);
      return;
    }
    try {
      await Cloud.instance.resetPassword(email);
      if (mounted) Device.toast(context, 'إذا الإيميل مسجّل، بيوصلك رابط تغيير كلمة المرور');
    } catch (e) {
      if (mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
    }
  }

  static bool _emailOk(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v.trim());

  InputDecoration _deco(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
        counterText: '',
        hintText: hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
        prefixIcon: Icon(icon, color: AppColors.textTertiary, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        errorStyle: AppText.caption.copyWith(color: AppColors.danger500),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.primary500, width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.danger500)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.danger500, width: 1.5)),
      );

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 6, top: 12), child: Text(t, style: AppText.captionMedium));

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
                          _trust(Icons.lock_rounded, 'بياناتك لك وحدك'),
                          const SizedBox(width: 8),
                          _trust(Icons.cloud_done_rounded, Cloud.instance.enabled || _LoginScreenState._preview ? 'حفظ سحابي' : 'نسخ احتياطي'),
                        ]),
                      ]),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(!_cloud ? 'أهلًا بك' : _signup ? 'حساب جديد' : 'أهلًا بك', style: AppText.h1),
                    Text(
                      !_cloud
                          ? 'اكتب اسمك وابدأ — فواتيرك تنحفظ على جوالك'
                          : _signup
                              ? 'سجّل بإيميلك عشان فواتيرك تنحفظ في السحابة وترجع لو غيّرت جوالك'
                              : 'سجّل دخولك بإيميلك للمتابعة',
                      style: AppText.body.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    if (!_cloud || _signup) ...[
                      _label('الاسم'),
                      TextFormField(
                        controller: _name,
                        maxLength: TextLimits.name,
                        inputFormatters: const [LatinDigitsFormatter()],
                        textInputAction: TextInputAction.next,
                        style: AppText.bodyMedium,
                        decoration: _deco('مثال: عبدالله الشهري', Icons.person_outline_rounded),
                        validator: (v) => cleanText(v, max: TextLimits.name).length < 2 ? 'اكتب اسمك' : null,
                      ),
                    ],
                    if (_cloud) ...[
                      _label('الإيميل'),
                      TextFormField(
                        controller: _email,
                        maxLength: TextLimits.email,
                        inputFormatters: const [LatinDigitsFormatter()],
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        textDirection: TextDirection.ltr,
                        style: AppText.bodyMedium,
                        decoration: _deco('name@example.com', Icons.alternate_email_rounded),
                        validator: (v) => _emailOk(v ?? '') ? null : 'اكتب إيميل صحيح',
                      ),
                      _label('كلمة المرور'),
                      TextFormField(
                        controller: _password,
                        maxLength: 128,
                        obscureText: _hide,
                        // لما يضغط «إظهار»: لوحة المفاتيح ما تتعلّم كلمة المرور ولا تصحّحها
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        autofillHints: [_signup ? AutofillHints.newPassword : AutofillHints.password],
                        textDirection: TextDirection.ltr,
                        style: AppText.bodyMedium,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: _deco(_signup ? '8 أحرف على الأقل' : '••••••••', Icons.lock_outline_rounded,
                            suffix: IconButton(
                              tooltip: _hide ? 'إظهار' : 'إخفاء',
                              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: AppColors.textTertiary, size: 20),
                              onPressed: () => setState(() => _hide = !_hide),
                            )),
                        validator: (v) {
                          final t = v ?? '';
                          if (!_signup) return t.isEmpty ? 'اكتب كلمة المرور' : null;
                          if (t.length < 8) return 'كلمة المرور لازم تكون 8 أحرف على الأقل';
                          if (!RegExp(r'[A-Za-z]').hasMatch(t) || !RegExp(r'\d').hasMatch(t)) return 'خلها فيها حروف وأرقام';
                          return null;
                        },
                      ),
                      if (!_signup)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(onPressed: _forgot, child: Text('نسيت كلمة المرور؟', style: AppText.captionMedium.copyWith(color: AppColors.primary600))),
                        )
                      else
                        const SizedBox(height: 14),
                    ] else
                      const SizedBox(height: 18),
                    AppButton(
                      _busy ? (_signup ? 'جاري إنشاء حسابك...' : 'جاري الدخول...') : !_cloud ? 'ابدأ' : _signup ? 'إنشاء الحساب' : 'تسجيل الدخول',
                      loading: _busy,
                      onPressed: _submit,
                    ),
                    if (_cloud) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: _busy ? null : () => setState(() => _signup = !_signup),
                          child: Text.rich(TextSpan(children: [
                            TextSpan(text: _signup ? 'عندك حساب؟ ' : 'ما عندك حساب؟ ', style: AppText.body.copyWith(color: AppColors.textSecondary)),
                            TextSpan(text: _signup ? 'سجّل دخول' : 'أنشئ حساب', style: AppText.title.copyWith(fontSize: 14, color: AppColors.primary600)),
                          ])),
                        ),
                      ),
                      Row(children: [
                        Expanded(child: Divider(color: AppColors.muted)),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('أو', style: AppText.caption.copyWith(color: AppColors.textTertiary))),
                        Expanded(child: Divider(color: AppColors.muted)),
                      ]),
                      const SizedBox(height: 14),
                      AppButton('المتابعة بدون حساب', kind: ButtonKind.outline, icon: Icons.person_outline_rounded, onPressed: () {
                        store.loginAsGuest();
                        _goHome();
                      }),
                    ],
                  ]),
                ),
              ),
              const Spacer(),
              Padding(
                padding: EdgeInsets.fromLTRB(30, 16, 30, 16 + MediaQuery.paddingOf(context).bottom),
                child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('بالمتابعة، أنت توافق على ', style: AppText.caption.copyWith(color: AppColors.textTertiary)),
                  InkWell(
                    onTap: () => Navigator.of(context).pushNamed(Routes.privacy),
                    child: Text('الشروط وسياسة الخصوصية', style: AppText.caption.copyWith(color: AppColors.primary600, fontWeight: FontWeight.w600)),
                  ),
                ]),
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

// ─────────────────────────────── الخصوصية ───────────────────────────────

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = [
    ('وش نحفظ؟', 'فواتيرك وبيانات الضمان وطلبات الصيانة اللي تضيفها، واسمك، وصور الفواتير وبطاقات الضمان وصور طلبات الصيانة.'),
    ('وين تنحفظ؟', 'على جوالك دائمًا. وإذا سجّلت بإيميلك، تنحفظ نسخة من بياناتك في حسابك على Google Firebase، وصورك على Amazon S3 (حاوية خاصة ومشفّرة)، عشان ترجع لو غيّرت جوالك.'),
    ('الاستيراد من الإيميل', 'اختياري. لو ربطت Gmail، ناخذ صلاحية قراءة فقط وندوّر في إيميلات نون وأمازون وجرير وإكسترا بس. الإيميلات تنقرا على جوالك وما تنحفظ ولا ترتفع لأي مكان، وما تنحفظ أي فاتورة إلا لما تراجعها وتضغط «حفظ»، وبعدها نلغي الصلاحية.'),
    ('رسائل البنك', 'اختياري. ضماني ما يقدر يقرا رسائلك؛ أنت اللي ترسل له رسالة الشراء (لصق أو مشاركة أو «الاختصارات»). تنقرا على جوالك، وما ينحفظ منها إلا المبلغ والمحل والتاريخ والتصنيف — بدون نص الرسالة ولا رقم البطاقة ولا الرصيد.'),
    ('مين يقدر يشوفها؟', 'أنت بس. قواعد الحماية في قاعدة البيانات وتخزين الصور تمنع أي حساب ثاني من قراءة بياناتك أو صورك أو تعديلها، والاتصال مشفّر.'),
    ('ما نبيع ولا نشارك', 'ما نشارك بياناتك مع أي جهة، وما فيه إعلانات ولا تتبّع.'),
    ('الكاميرا والصور', 'نستخدم الكاميرا لمسح رمز QR وتصوير الفاتورة فقط، وقت ما تطلب أنت.'),
    ('البصمة', 'قفل البصمة يتم بالكامل عن طريق نظام جوالك، وما توصلنا بصمتك أبدًا.'),
    ('حذف بياناتك', 'تقدر تحذف كل فواتيرك من «حسابي ← حذف كل الفواتير»، وتحذف حسابك وكل بياناته وصوره من السحابة من «حسابي ← حذف الحساب». ولما تحذف فاتورة تنحذف صورها من السحابة بعد.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          surfaceTintColor: Colors.transparent,
          title: Text('الشروط وسياسة الخصوصية', style: AppText.h3),
          iconTheme: IconThemeData(color: AppColors.textPrimary),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            for (final (title, body) in _sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.title),
                  const SizedBox(height: 4),
                  Text(body, style: AppText.body.copyWith(color: AppColors.textSecondary)),
                ]),
              ),
            Text('ضماني — مشروع مقرر تطوير تطبيقات الأندرويد، جامعة القصيم.', style: AppText.caption),
          ],
        ),
      );
}
