import 'dart:async';

import 'package:flutter/material.dart';

import '../data/backup.dart';
import '../data/cloud.dart';
import '../data/device.dart';
import '../data/lock.dart';
import '../data/rate_limit.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../data/text_clean.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'sync_banner.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  /// تأكيد الإيميل: يتحقق لو ضغط الرابط، وإلا يعرض إعادة الإرسال.
  Future<void> _verifyEmail(BuildContext context) async {
    try {
      if (await Cloud.instance.checkVerified()) {
        if (context.mounted) Device.toast(context, tr('تم تأكيد إيميلك', 'Your email is verified'));
        return;
      }
    } catch (e) {
      if (context.mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
      return;
    }
    if (!context.mounted) return;
    final email = Cloud.instance.user?.email ?? '';
    final resend = await confirmAction(context, tr('ما تأكد للحين', 'Not verified yet'), tr('افتح الإيميل اللي أرسلناه لـ $email واضغط الرابط اللي فيه، وبعدها ارجع واضغط «أكّد إيميلك». ما لقيته؟ شوف مجلد الرسائل غير المرغوب فيها (Spam).', 'Open the email we sent to $email and tap the link in it, then come back and tap “Verify your email”. Can’t find it? Check your spam folder.'), tr('أرسله مرة ثانية', 'Send again'));
    if (!resend || !context.mounted) return;
    try {
      await Cloud.instance.resendVerification();
      if (context.mounted) Device.toast(context, tr('أرسلنا الرابط مرة ثانية', 'We sent the link again'));
    } catch (e) {
      if (context.mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _editName(BuildContext context) async {
    final c = TextEditingController(text: store.userName == 'ضيف' ? '' : store.userName);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(tr('تعديل الاسم', 'Edit name'), style: AppText.h3),
        content: TextField(controller: c, autofocus: true, maxLength: TextLimits.name, inputFormatters: const [LatinDigitsFormatter()], style: AppText.bodyMedium, decoration: InputDecoration(hintText: tr('اسمك', 'Your name'), counterText: ''), onSubmitted: (v) => Navigator.of(ctx).pop(v)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty) store.setName(v);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([store, Cloud.instance]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final cloud = Cloud.instance;
    Widget stat(String n, String l) => Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(n, style: AppText.h2.copyWith(fontSize: 18, height: 26 / 18)), Text(l, style: AppText.caption)]));
    final reminders = store.products.where((p) => p.reminders.isNotEmpty && p.status != WarrantyStatus.expired).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        SizedBox(
          height: 236 + top,
          child: Stack(children: [
            StatusBar.onDark(child: Container(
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
                      child: Text(store.initial, style: AppText.h1.copyWith(fontSize: 28, color: const Color(0xFF0A6255))), // على أبيض في الوضعين
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(store.displayName, style: AppText.h2.copyWith(fontSize: 19, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (cloud.signedIn)
                          Text(cloud.user?.email ?? '', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.95)))
                        else
                          Text(cloud.enabled ? tr('بدون حساب — على هذا الجوال', 'No account — on this phone only') : tr('على هذا الجوال', 'On this phone'), style: AppText.captionMedium.copyWith(fontSize: 13, color: Colors.white.withValues(alpha: 0.95))),
                      ]),
                    ),
                    CircleIconButton(Icons.edit_outlined, label: tr('تعديل الاسم', 'Edit name'), size: 44, iconSize: 20, bg: Colors.white.withValues(alpha: 0.18), color: Colors.white, bordered: false, onTap: () => _editName(context)),
                  ]),
                ),
              ]),
            )),
            PositionedDirectional(
              start: 20,
              end: 20,
              top: 150 + top,
              child: Container(
                height: 80,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), boxShadow: AppShadows.card),
                child: Row(children: [
                  stat('${store.products.length}', tr('فاتورة', 'Invoices')),
                  Container(width: 1, height: 34, color: AppColors.divider),
                  stat('${store.underWarranty}', tr('ضمان ساري', 'Active warranties')),
                  Container(width: 1, height: 34, color: AppColors.divider),
                  stat('${store.openClaims}', tr('طلب صيانة', 'Repair requests')),
                ]),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(children: [
            _group(tr('البيانات والأمان', 'Data & security'), [
              if (cloud.signedIn && !cloud.emailVerified)
                _tile(Icons.mark_email_unread_outlined, tr('أكّد إيميلك', 'Verify your email'), tone: Tone.warning, sub: tr('اضغط الرابط اللي وصلك على إيميلك، وبعدها اضغط هنا', 'Tap the link we emailed you, then tap here'), onTap: () => _verifyEmail(context)),
              if (cloud.signedIn)
                _tile(cloud.lastError != null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined, tr('الحفظ السحابي', 'Cloud backup'),
                    sub: cloud.syncing
                        ? tr('جاري المزامنة...', 'Syncing...')
                        : cloud.lastError != null || cloud.pending
                            ? tr('فيه تعديلات ما ارتفعت — اضغط للمحاولة', 'Some changes haven’t synced — tap to retry')
                            : cloud.lastSync != null
                                ? tr('آخر مزامنة ${fmtTime(cloud.lastSync!)} · ${store.products.length} فاتورة', 'Last synced ${fmtTime(cloud.lastSync!)} · ${nEn(store.products.length, 'invoice')}')
                                : tr('${store.products.length} فاتورة', nEn(store.products.length, 'invoice')),
                    onTap: cloud.syncing ? null : () => syncNow(context)),
              if (cloud.signedIn && cloud.imagesEnabled)
                _tile(cloud.imagesUnavailable ? Icons.hide_image_outlined : Icons.photo_library_outlined, tr('نسخة الصور', 'Photo backup'),
                    sub: !cloud.emailVerified
                        ? tr('تشتغل بعد ما تأكّد إيميلك — صورك محفوظة على جوالك', 'Starts once you verify your email — your photos are saved on this phone')
                        : cloud.imagesUnavailable
                        ? tr('غير مفعّلة بعد — صورك محفوظة على جوالك', 'Not available yet — your photos are saved on this phone')
                        : cloud.imagesPending > 0
                            ? tr('${cloud.imagesPending} صورة بانتظار الرفع', '${nEn(cloud.imagesPending, 'photo')} waiting to upload')
                            : cloud.imagesBackedUp == 0
                                ? tr('صور فواتيرك ترتفع لحسابك تلقائيًا', 'Your invoice photos upload to your account automatically')
                                : tr('${cloud.imagesBackedUp} صورة محفوظة في حسابك', '${nEn(cloud.imagesBackedUp, 'photo')} saved to your account'),
                    onTap: cloud.syncImages),
              if (!cloud.signedIn && cloud.enabled)
                _tile(Icons.cloud_upload_outlined, tr('احفظ فواتيرك في السحابة', 'Back up your invoices'), sub: tr('سجّل بإيميلك وترجع فواتيرك لو غيّرت جوالك', 'Sign up with your email to get your invoices back if you change phones'), onTap: () => Navigator.of(context).pushNamed(Routes.login))
              else if (!cloud.signedIn)
                _tile(Icons.phone_android_rounded, tr('بياناتك محفوظة على جوالك', 'Your data is saved on this phone'), sub: tr('${store.products.length} فاتورة · تُحفظ تلقائيًا', '${nEn(store.products.length, 'invoice')} · saved automatically')),
              _tile(Icons.fingerprint_rounded, tr('قفل التطبيق بالبصمة', 'Biometric app lock'), sub: tr('يُطلب عند فتح التطبيق', 'Asked for when you open the app'), toggle: store.biometric, onToggle: (v) async {
                if (!await AppLock.available()) {
                  if (context.mounted) Device.toast(context, tr('جهازك ما يدعم القفل بالبصمة', 'This phone doesn’t support biometric lock'), icon: Icons.error_outline_rounded);
                  return;
                }
                if (await AppLock.authenticate(v ? tr('تأكيد تفعيل القفل', 'Confirm turning on the app lock') : tr('تأكيد إيقاف القفل', 'Confirm turning off the app lock'))) store.setBiometric(v);
              }),
              _tile(Icons.backup_outlined, tr('حفظ نسخة احتياطية', 'Save a backup'), sub: tr('فواتيرك ومصاريفك ووثائقك والصور في ملف واحد', 'Your invoices, expenses, documents and photos in one file'), onTap: () async {
                if (!await confirmAction(context, tr('حفظ نسخة احتياطية؟', 'Save a backup?'), tr('الملف فيه كل فواتيرك ومصاريفك ومواعيد وثائقك وصورك، وأي أحد يوصل له يقدر يقراه. احفظه في مكان خاص فيك، ولا ترسله لأحد.', 'The file contains all your invoices, expenses, document dates and photos, and anyone who gets it can read it. Keep it somewhere private and don’t send it to anyone.'), tr('حفظ', 'Save'))) return;
                final ok = await Backup.export();
                if (!ok && context.mounted) Device.toast(context, tr('ما قدرنا نجهز النسخة، حاول مرة ثانية', 'We couldn’t create the backup. Please try again.'), icon: Icons.error_outline_rounded);
              }),
              _tile(Icons.settings_backup_restore_rounded, tr('استرجاع نسخة احتياطية', 'Restore a backup'), last: store.ownerUid != null, onTap: () async {
                if (!await confirmAction(context, tr('استرجاع نسخة احتياطية؟', 'Restore a backup?'), cloud.signedIn ? tr('بنستبدل فواتيرك ومصاريفك ووثائقك الحالية (هنا وفي حسابك) باللي في الملف.', 'Your current invoices, expenses and documents (here and in your account) will be replaced with the ones in the file.') : tr('بنستبدل فواتيرك ومصاريفك ووثائقك الحالية باللي في الملف.', 'Your current invoices, expenses and documents will be replaced with the ones in the file.'), tr('اختيار الملف', 'Choose file'))) return;
                try {
                  final n = await Backup.import();
                  if (n != null && context.mounted) Device.toast(context, tr('تم استرجاع ${n == 1 ? tr('فاتورة واحدة', '1 invoice') : '$n فاتورة'}', '${nEn(n, 'invoice')} restored'));
                } on BackupError catch (e) {
                  if (context.mounted) Device.toast(context, e.message, icon: Icons.error_outline_rounded);
                }
              }),
              // لمن بدون حساب بس: مع حساب كانت تحذف فواتيره الحقيقية من السحابة
              if (store.ownerUid == null)
                _tile(Icons.restart_alt_rounded, tr('استرجاع البيانات التجريبية', 'Restore sample data'), tone: Tone.gold, last: true, onTap: () async {
                  if (await confirmAction(context, tr('استرجاع البيانات التجريبية؟', 'Restore sample data?'), tr('بنستبدل فواتيرك الحالية بالفواتير التجريبية.', 'Your current invoices will be replaced with sample invoices.'), tr('استرجاع', 'Restore'), danger: true)) store.resetDemo();
                }),
            ]),
            _group(tr('مواعيدي', 'My dates'), [
              _tile(Icons.event_available_outlined, tr('مواعيد وثائقي', 'My documents'), tone: Tone.indigo, last: true, sub: tr('الاستمارة والتأمين والإقامة والجواز: ننبهك قبل ما تنتهي', 'Car registration, insurance, Iqama, passport: reminders before they expire'), value: store.docs.isEmpty ? null : '${store.docs.length}', onTap: () => Navigator.of(context).pushNamed(Routes.documents)),
            ]),
            _group(tr('التفضيلات', 'Preferences'), [
              _tile(Icons.notifications_none_rounded, tr('التنبيهات', 'Reminders'), tone: Tone.gold, sub: Reminders.supported ? tr('تذكير قبل انتهاء الضمان ومهلة الاسترجاع', 'Before a warranty or return period ends') : null, value: reminders == 1 ? tr('منتج واحد', '1 product') : tr('$reminders منتج', '$reminders products'), onTap: () {
                Reminders.requestPermission();
                Navigator.of(context).pushNamed(Routes.notifications);
              }),
              if (Reminders.supported)
                _tile(Icons.notifications_active_outlined, tr('جرّب التنبيه', 'Test a reminder'), tone: Tone.gold, sub: tr('يوصلك إشعار بعد 10 ثواني — اطلع من التطبيق أو اقفل الجوال', 'You’ll get a notification in 10 seconds — leave the app or lock your phone'), onTap: () async {
                  try {
                    Limits.testNotice.hit();
                  } on RateLimited catch (e) {
                    Device.toast(context, e.message, icon: Icons.timer_outlined);
                    return;
                  }
                  final ok = await Reminders.sendTest(store.products);
                  if (!context.mounted) return;
                  Device.toast(context, ok ? tr('بيوصلك الإشعار بعد 10 ثواني', 'You’ll get the notification in 10 seconds') : tr('فعّل الإشعارات لضماني من الإعدادات', 'Turn on notifications for Damani in Settings'), icon: ok ? Icons.notifications_active_outlined : Icons.error_outline_rounded);
                }),
              _tile(Icons.dark_mode_outlined, tr('المظهر', 'Appearance'), tone: Tone.indigo, value: _themeLabels[store.themeMode], onTap: () => _pickTheme(context)),
              _tile(Icons.language_rounded, tr('اللغة', 'Language'), tone: Tone.sky, value: tr('العربية', 'English'), last: true, onTap: () => _pickLanguage(context)),
            ]),
            _group(tr('المساعدة', 'Help'), [
              _tile(Icons.support_agent_rounded, tr('تواصل معنا', 'Contact us'), onTap: Device.support),
              _tile(Icons.info_outline_rounded, tr('عن ضماني', 'About Damani'), value: tr('الإصدار 1.0', 'Version 1.0'), onTap: () => showAboutDialog(
                    context: context,
                    applicationName: tr('ضماني', 'Damani'),
                    applicationVersion: '1.0.0',
                    applicationIcon: const ShieldLogo(size: 44),
                    children: [Text(tr('لا فاتورة تضيع، ولا ضمان يفوتك.\n\nمشروع طلابي — جامعة القصيم، الكلية التطبيقية بعنيزة.\nإبراهيم نعيم العبودي · علي إبراهيم العدل\nإشراف: د. عبدالعزيز البقمي', 'Never lose an invoice. Never miss a warranty.\n\nA student project — Qassim University, Applied College in Unaizah.\nIbrahim Naeem Alaboudi · Ali Ibrahim Aladl\nSupervised by Dr. Abdulaziz Albaqami'), style: AppText.caption.copyWith(height: 1.7))],
                  )),
              _tile(Icons.delete_outline_rounded, tr('حذف كل الفواتير', 'Delete all invoices'), danger: true, onTap: () async {
                if (await confirmAction(context, tr('حذف كل الفواتير؟', 'Delete all invoices?'), cloud.signedIn ? tr('بتنحذف كل الفواتير وطلبات الضمان والمصاريف من جوالك ومن حسابك في السحابة، وما تقدر ترجعها.', 'All invoices, warranty requests and expenses will be deleted from this phone and from your cloud account. This can’t be undone.') : tr('بتنحذف كل الفواتير وطلبات الضمان والمصاريف من جهازك، وما تقدر ترجعها.', 'All invoices, warranty requests and expenses will be deleted from this phone. This can’t be undone.'), tr('حذف', 'Delete'), danger: true)) store.clearAll();
              }),
              if (cloud.signedIn)
                _tile(Icons.person_remove_outlined, tr('حذف الحساب', 'Delete account'), danger: true, onTap: () => _deleteAccount(context)),
              _tile(Icons.logout_rounded, tr('تسجيل الخروج', 'Sign out'), danger: true, last: true, onTap: () async {
                // بيانات حساب (حتى لو جلسته انتهت لحالها): تنمسح من الجوال، وإلا يشوفها اللي يدخل بعده «بدون حساب»
                if (cloud.signedIn || store.ownerUid != null) {
                  if (!await confirmAction(context, tr('تسجيل الخروج؟', 'Sign out?'), tr('فواتيرك محفوظة في حسابك وبتنمسح من هذا الجوال، وترجع لما تسجّل دخول. الصور ما تنحفظ في السحابة، فاحفظ نسخة احتياطية إذا تبيها.', 'Your invoices are saved to your account. They’ll be removed from this phone and come back when you sign in. Photos aren’t stored in the cloud, so save a backup first if you want to keep them.'), tr('خروج', 'Sign out'), danger: true)) return;
                  if (!context.mounted) return;
                  // لو فيه تعديل ما وصل للحساب (النت مقطوع) نقول له قبل ما يضيع
                  if (cloud.unsaved) await _wait(context, tr('نحفظ آخر تعديلاتك في حسابك...', 'Saving your latest changes to your account...'), cloud.flush);
                  if (cloud.unsaved) {
                    if (!context.mounted || !await confirmAction(context, tr('فيه تعديلات ما وصلت لحسابك', 'Some changes haven’t reached your account'), tr('لو طلعت الحين بتضيع آخر تعديلاتك وما ترجع. الأحسن تنتظر لين يرجع النت، أو تحفظ نسخة احتياطية.', 'If you sign out now, you’ll lose your latest changes for good. It’s better to wait until you’re back online, or save a backup.'), tr('اطلع وضيّعها', 'Sign out anyway'), danger: true)) return;
                  }
                  await cloud.signOut(force: true);
                  await store.wipeDevice();
                }
                store.logout();
                if (context.mounted) Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
              }),
            ]),
          ]),
        ),
      ],
    );
  }

  /// يغطي الشاشة لين يخلص [job]، عشان ما ينضغط شي وإحنا نحذف أو نطلع.
  Future<void> _wait(BuildContext context, String text, Future<void> Function() job) async {
    final nav = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.surface,
          content: Row(children: [const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)), const SizedBox(width: 16), Expanded(child: Text(text, style: AppText.body))]),
        ),
      ),
    );
    unawaited(nav.push(route));
    try {
      await job();
    } finally {
      if (route.isActive) nav.removeRoute(route);
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final c = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(tr('حذف الحساب نهائيًا؟', 'Delete account permanently?'), style: AppText.h3),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('بنحذف حسابك وكل فواتيرك من السحابة ومن هذا الجوال، وما تقدر ترجعها. اكتب كلمة المرور للتأكيد:', 'Your account and all your invoices will be deleted from the cloud and from this phone. This can’t be undone. Enter your password to confirm:'), style: AppText.body.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(controller: c, obscureText: true, autofocus: true, autocorrect: false, enableSuggestions: false, textDirection: TextDirection.ltr, decoration: InputDecoration(hintText: tr('كلمة المرور', 'Password'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إلغاء', 'Cancel'), style: AppText.title.copyWith(color: AppColors.textSecondary))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(c.text), child: Text(tr('حذف الحساب', 'Delete account'), style: AppText.title.copyWith(color: AppColors.danger500))),
        ],
      ),
    );
    if (password == null || password.isEmpty || !context.mounted) return;
    try {
      await _wait(context, tr('نحذف حسابك وبياناتك...', 'Deleting your account and data...'), () async {
        await Cloud.instance.deleteAccount(password);
        await store.wipeDevice();
      });
      store.logout();
      if (context.mounted) Navigator.of(context).pushNamedAndRemoveUntil(Routes.login, (_) => false);
    } catch (e) {
      if (context.mounted) Device.toast(context, authMessage(e), icon: Icons.error_outline_rounded);
    }
  }

  static Map<String, String> get _themeLabels => {'system': tr('حسب الجوال', 'Same as phone'), 'light': tr('فاتح', 'Light'), 'dark': tr('داكن', 'Dark')};

  Future<void> _pickTheme(BuildContext context) async {
    final mode = await showSheet<String>(
      context,
      (ctx) => OptionsSheet(title: tr('المظهر', 'Appearance'), options: [
        for (final (key, icon) in const [('system', Icons.brightness_auto_rounded), ('light', Icons.light_mode_outlined), ('dark', Icons.dark_mode_outlined)])
          _option(ctx, key, _themeLabels[key]!, selected: store.themeMode == key, icon: icon),
      ]),
    );
    if (mode != null) store.setThemeMode(mode);
  }

  /// كل لغة مكتوبة باسمها، عشان اللي دخل اللغة الغلط يعرف يرجع.
  Future<void> _pickLanguage(BuildContext context) async {
    final code = await showSheet<String>(
      context,
      (ctx) => OptionsSheet(title: tr('اللغة', 'Language'), options: [
        for (final (key, name) in const [('ar', 'العربية'), ('en', 'English')]) _option(ctx, key, name, selected: store.language == key),
      ]),
    );
    if (code != null && code != store.language) store.setLanguage(code);
  }

  Widget _option(BuildContext ctx, String key, String title, {required bool selected, IconData? icon}) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: icon == null ? null : Icon(icon, color: AppColors.primary600),
        title: Text(title, style: AppText.bodyMedium),
        trailing: selected ? Icon(Icons.check_circle_rounded, color: AppColors.primary600) : null,
        onTap: () => Navigator.of(ctx).pop(key),
      );

  Widget _group(String title, List<Widget> kids) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8), child: Text(title, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w700))),
          AppCard(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2), child: Column(children: kids)),
        ]),
      );

  Widget _tile(IconData icon, String title, {Tone tone = Tone.primary, String? sub, String? value, bool? toggle, ValueChanged<bool>? onToggle, bool danger = false, bool last = false, VoidCallback? onTap}) {
    final t = danger ? Tone.danger : tone;
    return Semantics(
      container: true,
      toggled: toggle,
      child: InkWell(
      onTap: onTap ?? (toggle != null ? () => onToggle?.call(!toggle) : null),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 20, color: t.fg)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600, color: danger ? AppColors.dangerText : AppColors.textPrimary)),
                if (sub != null) Text(sub, style: AppText.caption),
              ]),
            ),
            if (value != null) ...[Text(value, style: AppText.caption), const SizedBox(width: 4)],
            if (toggle != null)
              ToggleShape(toggle)
            else if (!danger && onTap != null)
              Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
          ]),
        ),
        if (!last) Divider(height: 1, indent: 50, color: AppColors.divider),
      ]),
    ));
  }
}
