import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/auto_sms.dart';
import '../data/device.dart';
import '../data/store.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// خطوة في دليل الآيفون: **ضغطة وحدة بس**، وصورتها مقصوصة ومكبّرة على المكان اللي ينضغط.
/// [w] و[h] مقاس الصورة، عشان مكانها ينحجز قبل ما تنفتح وما تنط الشاشة.
typedef SetupStep = ({String title, String text, String image, double w, double h});

/// إعداد التسجيل التلقائي لرسائل البنك:
/// - الآيفون: دليل صفحة صفحة لتطبيق «الاختصارات» (أبل ما تسمح لأي تطبيق يقرا الرسائل).
/// - أندرويد: زر تشغيل واحد، وقبله إفصاح واضح (شرط Google Play).
/// الزر اللي فوق يبدّل الشرح **والصور** مع بعض: «الاختصارات» تطلع بلغة الجوال، وممكن تختلف عن لغة ضماني.
class SmsSetupScreen extends StatefulWidget {
  const SmsSetupScreen({super.key, this.ios});

  /// للاختبارات: نجبر شكل iPhone أو Android.
  final bool? ios;

  static const iosStepsAr = <SetupStep>[
    (title: 'افتح «الاختصارات»', text: 'اضغط الزر الأخضر تحت، وبتطلع لك هذي الشاشة. طلعت «وصف اختصار» بدالها؟ اضغط «تعديل» فوق. طلعت لك قائمة؟ اضغط +.', image: 'assets/guide/ios_01.webp', w: 1080, h: 1501),
    (title: 'اضغط «التحكم التلقائي»', text: 'تحصله تحت البحث على طول.', image: 'assets/guide/ios_02.webp', w: 1080, h: 509),
    (title: 'اضغط «رسالة»', text: 'انزل شوي لين «التواصل»، وبتحصلها تحته.', image: 'assets/guide/ios_03.webp', w: 1080, h: 524),
    (title: 'اضغط «المرسِل» الفاتح', text: 'فيه ثنتين جنب بعض. اضغط اللي لونها فاتح.', image: 'assets/guide/ios_04.webp', w: 1080, h: 634),
    (title: 'اكتب اسم بنكك', text: 'مثل ما يطلع فوق رسائله بالضبط، حرف بحرف. هذا مثال بنك الراجحي.', image: 'assets/guide/ios_05.webp', w: 1080, h: 349),
    (title: 'اضغط زر الإدخال', text: 'هو اللي فيه سهم، تحت في الكيبورد. بيصير الاسم أزرق.', image: 'assets/guide/ios_06.webp', w: 1080, h: 629),
    (title: 'اضغط علامة الصح', text: 'بعد ما تصير زرقا.', image: 'assets/guide/ios_07.webp', w: 1080, h: 349),
    (title: 'اضغط «بحث»', text: 'الشريط اللي تحت الشاشة.', image: 'assets/guide/ios_08.webp', w: 1080, h: 630),
    (title: 'اكتب «ضماني» واضغط السطر', text: 'اللي مكتوب فيه «سجّل رسالة بنك في ضماني».', image: 'assets/guide/ios_09.webp', w: 1080, h: 761),
    (title: 'اضغط «نص الرسالة»', text: 'الكلمة الفاتحة اللي جنب «سجّل».', image: 'assets/guide/ios_10.webp', w: 1080, h: 817),
    (title: 'اضغط «إدخال الاختصار»', text: 'في الشريط اللي فوق الكيبورد. ما شفتها؟ اسحب الشريط يمين ويسار.', image: 'assets/guide/ios_11.webp', w: 1080, h: 711),
    (title: 'اضغط سهم الرجوع فوق', text: 'وينحفظ لحاله. طلعت لك أشياء زيادة فوق؟ عادي، لا تغيّر شي.', image: 'assets/guide/ios_12.webp', w: 1080, h: 692),
    (title: 'خلاص، اشتغل', text: 'تأكد إن الزر أخضر. من الحين كل رسالة شراء تنسجل في «المصاريف» لحالها.', image: 'assets/guide/ios_13.webp', w: 1080, h: 871),
  ];

  /// أسماء الأزرار هنا نفس اللي في آيفون لغته إنجليزي بالضبط.
  static const iosStepsEn = <SetupStep>[
    (title: 'Open Shortcuts', text: 'Tap the green button below and this screen appears. Seeing “Describe a shortcut” instead? Tap “Edit” at the top. Seeing a list? Tap +.', image: 'assets/guide/en/ios_01.webp', w: 1080, h: 1501),
    (title: 'Tap “Automation”', text: 'It’s right under the search bar.', image: 'assets/guide/en/ios_02.webp', w: 1080, h: 509),
    (title: 'Tap “Message”', text: 'Scroll down a little to “Communication”. It’s right under that.', image: 'assets/guide/en/ios_03.webp', w: 1080, h: 524),
    (title: 'Tap the lighter “Sender”', text: 'There are two next to each other. Tap the lighter one.', image: 'assets/guide/en/ios_04.webp', w: 1080, h: 634),
    (title: 'Type your bank’s name', text: 'Exactly as it appears at the top of its messages, letter for letter. This example is Al Rajhi Bank.', image: 'assets/guide/en/ios_05.webp', w: 1080, h: 349),
    (title: 'Tap the return key', text: 'The one with the arrow, at the bottom of the keyboard. The name turns blue.', image: 'assets/guide/en/ios_06.webp', w: 1080, h: 629),
    (title: 'Tap the check mark', text: 'Once it turns blue.', image: 'assets/guide/en/ios_07.webp', w: 1080, h: 349),
    (title: 'Tap “Search”', text: 'The bar at the bottom of the screen.', image: 'assets/guide/en/ios_08.webp', w: 1080, h: 630),
    (title: 'Type “Damani”, then tap the row', text: 'The one that says “Log bank message in Damani”.', image: 'assets/guide/en/ios_09.webp', w: 1080, h: 761),
    (title: 'Tap “Message Text”', text: 'The lighter words next to “Log”.', image: 'assets/guide/en/ios_10.webp', w: 1080, h: 817),
    (title: 'Tap “Shortcut Input”', text: 'It’s in the bar above the keyboard. Can’t see it? Swipe that bar left.', image: 'assets/guide/en/ios_11.webp', w: 1080, h: 711),
    (title: 'Tap the back arrow at the top', text: 'It saves by itself. Extra boxes showed up? That’s normal, leave them as they are.', image: 'assets/guide/en/ios_12.webp', w: 1080, h: 692),
    (title: 'Done, it’s on', text: 'Make sure the switch is green. From now on, every purchase message is logged in Expenses for you.', image: 'assets/guide/en/ios_13.webp', w: 1080, h: 871),
  ];

  @override
  State<SmsSetupScreen> createState() => _SmsSetupScreenState();
}

class _SmsSetupScreenState extends State<SmsSetupScreen> {
  /// يبدأ بلغة التطبيق.
  bool _en = Lang.en;

  String _t(String ar, String en) => _en ? en : ar;

  @override
  Widget build(BuildContext context) {
    final isIos = widget.ios ?? (!kIsWeb && Platform.isIOS);
    return Directionality(
      textDirection: _en ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            TopBar(title: _t('التسجيل التلقائي', 'Automatic logging')),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: GuideLanguageSwitch(english: _en, onChanged: (v) => setState(() => _en = v)),
            ),
            Expanded(child: isIos ? IosSetupGuide(english: _en) : AndroidSetup(english: _en)),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────── الآيفون ───────────────────────────────

/// صفحة لكل ضغطة: فوقها وين وصلت، وتحتها «التالي». المستخدم يروح للاختصارات ويرجع، والصفحة تبقى مكانها.
class IosSetupGuide extends StatefulWidget {
  const IosSetupGuide({super.key, required this.english});
  final bool english;
  @override
  State<IosSetupGuide> createState() => _IosSetupGuideState();
}

class _IosSetupGuideState extends State<IosSetupGuide> {
  /// آخر صفحة وصلها: لو طلع من الشاشة ورجع يكمل منها (لين يتسكر التطبيق).
  static int _last = 0;
  late final _pages = PageController(initialPage: _last);
  late int _page = _last;

  String _t(String ar, String en) => widget.english ? en : ar;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => MediaQuery.disableAnimationsOf(context)
      ? _pages.jumpToPage(page)
      : _pages.animateToPage(page, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);

  /// يفتح «اختصار جديد» جاهز. لو آيفون قديم ما عرف الرابط، يفتح تطبيق الاختصارات نفسه.
  Future<void> _openShortcuts() async {
    if (await Device.link('shortcuts://create-automation') || await Device.link('shortcuts://')) return;
    if (mounted) Device.toast(context, _t('ما انفتح. افتح تطبيق «الاختصارات» من جوالك.', 'It didn’t open. Open the Shortcuts app yourself.'), icon: Icons.info_outline_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.english ? SmsSetupScreen.iosStepsEn : SmsSetupScreen.iosStepsAr;
    final last = _page == steps.length - 1;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Row(children: [
          Text(_t('الخطوة ${_page + 1} من ${steps.length}', 'Step ${_page + 1} of ${steps.length}'), style: AppText.captionMedium.copyWith(fontSize: 13)),
          const SizedBox(width: 12),
          Expanded(child: ProgressLine(value: (_page + 1) / steps.length)),
        ]),
      ),
      Expanded(
        child: PageView.builder(
          controller: _pages,
          itemCount: steps.length,
          onPageChanged: (i) => setState(() => _last = _page = i),
          itemBuilder: (_, i) => _StepPage(
            step: steps[i],
            zoomLabel: _t('صورة الخطوة ${i + 1}. اضغط للتكبير', 'Picture for step ${i + 1}. Tap to enlarge'),
            footer: i == steps.length - 1 ? [const SizedBox(height: 16), _tips(), const SizedBox(height: 12), _PrivacyNote(english: widget.english, ios: true)] : const [],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_page == 0) ...[
            AppButton(_t('افتح «الاختصارات»', 'Open Shortcuts'), icon: Icons.open_in_new_rounded, onPressed: _openShortcuts),
            const SizedBox(height: 8),
          ],
          Row(children: [
            if (_page > 0) ...[
              AppButton(_t('السابق', 'Back'), expand: false, kind: ButtonKind.outline, onPressed: () => _go(_page - 1)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: AppButton(
                last ? _t('تم', 'Done') : _t('التالي', 'Next'),
                kind: _page == 0 ? ButtonKind.outline : ButtonKind.primary,
                onPressed: () {
                  if (!last) return _go(_page + 1);
                  _last = 0;
                  Navigator.of(context).maybePop();
                },
              ),
            ),
          ]),
        ]),
      ),
    ]);
  }

  Widget _tips() => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_t('لو احتجت', 'If you need help'), style: AppText.title),
          const SizedBox(height: 6),
          for (final s in [
            _t('الصور من iOS 27. في النسخ الأقدم الشكل يختلف شوي، بس الأسماء نفسها.', 'The pictures are from iOS 27. Older versions look a little different, but the names are the same.'),
            _t('عندك أكثر من بنك؟ اضغط + اللي جنب اسم البنك وأضف الثاني.', 'More than one bank? Tap + next to the bank’s name and add the other one.'),
            _t('ما انسجلت رسالة؟ تأكد إن اسم البنك مكتوب مثل ما يطلع في رسائلك بالضبط.', 'A message wasn’t logged? Check that the bank’s name matches your messages exactly.'),
            _t('لسا ما اشتغل؟ افتح الاختصار، اضغط زر المعلومات (i) تحت، بعدين «الخصوصية»، وشغّل «السماح بالتشغيل عند القفل».',
                'Still not working? Open the automation, tap the info button (i) at the bottom, then “Privacy”, and turn on “Allow Running When Locked”.'),
          ])
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $s', style: AppText.body.copyWith(color: AppColors.textSecondary))),
        ]),
      );
}

class _StepPage extends StatelessWidget {
  const _StepPage({required this.step, required this.zoomLabel, required this.footer});
  final SetupStep step;
  final String zoomLabel;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(header: true, child: Text(step.title, style: AppText.h2)),
            const SizedBox(height: 4),
            Text(step.text, style: AppText.body.copyWith(fontSize: 15, height: 1.6, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            Semantics(
              label: zoomLabel,
              button: true,
              child: GestureDetector(
                onTap: () => showDialog<void>(
                  context: context,
                  barrierColor: Colors.black87,
                  builder: (ctx) => GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: InteractiveViewer(maxScale: 4, child: Center(child: Image.asset(step.image))),
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    // الصورة كاملة تبان بدون نزول قد ما نقدر
                    constraints: BoxConstraints(maxWidth: 420, maxHeight: box.maxHeight < 360 ? 360 : box.maxHeight * 0.74),
                    child: AspectRatio(
                      aspectRatio: step.w / step.h,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
                        child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset(step.image, fit: BoxFit.cover, excludeFromSemantics: true)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ...footer,
          ]),
        ),
      );
}

// ─────────────────────────────── أندرويد ───────────────────────────────

/// زر واحد: تشغيل، إفصاح، إذن النظام، وخلاص. ولو ما يبي يعطي الإذن، المشاركة تشتغل بدونه.
class AndroidSetup extends StatefulWidget {
  const AndroidSetup({super.key, required this.english});
  final bool english;
  @override
  State<AndroidSetup> createState() => _AndroidSetupState();
}

class _AndroidSetupState extends State<AndroidSetup> with WidgetsBindingObserver {
  bool? _supported;
  bool _on = false, _blocked = false, _busy = false;

  String _t(String ar, String en) => widget.english ? en : ar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// رجع من إعدادات الجوال: ممكن عطى الإذن أو سحبه.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final supported = await AutoSms.supported();
    final on = supported && await AutoSms.active();
    final granted = supported && await AutoSms.granted();
    if (!mounted) return;
    setState(() {
      _supported = supported;
      _on = on;
      if (granted) _blocked = false;
    });
  }

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    if (!on) {
      await AutoSms.disable();
      return _refresh();
    }
    // الإفصاح أول، وبعده نافذة النظام على طول. الإغلاق بأي طريقة غير «موافق» = لا.
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SmsDisclosureSheet(english: widget.english),
    );
    if (agreed != true || !mounted) return;
    setState(() => _busy = true);
    final r = await AutoSms.enable();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _blocked = r == SmsPermission.blocked;
    });
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final supported = _supported;
    if (supported == null) return const SizedBox.shrink();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      if (supported) ...[
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ProductTile(icon: _on ? Icons.check_circle_rounded : Icons.sms_outlined, tone: Tone.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_on ? _t('شغّال', 'On') : _t('مطفي', 'Off'), style: AppText.h3),
                  Text(_on ? _t('أي رسالة شراء من بنكك تنسجل لحالها.', 'Purchase messages from your bank are logged for you.') : _t('شغّله مرة وحدة، وكل رسالة شراء تنسجل لحالها.', 'Turn it on once, and every purchase message is logged for you.'), style: AppText.body.copyWith(color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            _on
                ? AppButton(_t('إيقاف', 'Turn off'), kind: ButtonKind.outline, onPressed: () => _toggle(false))
                : AppButton(_t('تشغيل', 'Turn on'), icon: Icons.bolt_rounded, loading: _busy, onPressed: () => _toggle(true)),
          ]),
        ),
        if (_blocked) ...[const SizedBox(height: 12), _blockedCard()],
        const SizedBox(height: 20),
        Text(_t('كيف تشغّله', 'How to turn it on'), style: AppText.h3),
        const SizedBox(height: 8),
        for (final (i, s) in [
          _t('اضغط «تشغيل» فوق.', 'Tap “Turn on” above.'),
          _t('اقرا الشرح، واضغط «موافق».', 'Read the explanation and tap “Agree”.'),
          _t('يسألك الجوال عن الرسائل: اضغط «السماح» (Allow).', 'Your phone asks about SMS messages: tap “Allow”.'),
          _t('خلاص. جرّب تشتري شي، وافتح «المصاريف» وبتلقاها.', 'That’s it. After your next purchase, open Expenses and you’ll find it.'),
        ].indexed)
          _numbered(i + 1, s),
        const SizedBox(height: 20),
      ],
      Text(supported ? _t('ما تبي تعطي الإذن؟', 'Prefer not to allow it?') : _t('سجّلها بالمشاركة', 'Log it by sharing'), style: AppText.h3),
      const SizedBox(height: 8),
      for (final (i, s) in [
        _t('افتح رسالة البنك، واضغط عليها ضغطة طويلة.', 'Open the bank message, then touch and hold it.'),
        _t('اختر «مشاركة».', 'Tap “Share”.'),
        _t('اختر «ضماني»، وتنسجل على طول.', 'Choose “Damani”. It’s logged right away.'),
      ].indexed)
        _numbered(i + 1, s),
      const SizedBox(height: 16),
      _PrivacyNote(english: widget.english, ios: false, auto: supported),
    ]);
  }

  /// الجوال رفض بدون ما يسأل: رفضه المستخدم قبل، أو النسخة من برا Google Play (أندرويد 15+ يقفل الإذن).
  Widget _blockedCard() => AppCard(
        color: AppColors.warning50,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_t('الجوال مانع الإذن', 'Your phone is blocking this permission'), style: AppText.title),
          const SizedBox(height: 8),
          for (final (i, s) in [
            _t('اضغط «افتح الإعدادات» تحت.', 'Tap “Open settings” below.'),
            _t('لو نزّلت ضماني من برا Google Play: اضغط النقاط الثلاث فوق، واختر «السماح بالإعدادات المقيّدة».', 'If you installed Damani from outside Google Play: tap the three dots at the top and choose “Allow restricted settings”.'),
            _t('اضغط «الأذونات»، بعدين «الرسائل القصيرة»، واختر «السماح».', 'Tap “Permissions”, then “SMS”, and choose “Allow”.'),
            _t('ارجع لضماني واضغط «تشغيل».', 'Come back to Damani and tap “Turn on”.'),
          ].indexed)
            _numbered(i + 1, s),
          const SizedBox(height: 6),
          AppButton(_t('افتح الإعدادات', 'Open settings'), kind: ButtonKind.outline, icon: Icons.settings_outlined, height: 48, onPressed: AutoSms.openSettings),
        ]),
      );

  Widget _numbered(int n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.primary600, shape: BoxShape.circle),
            child: Text('$n', style: AppText.label.copyWith(color: Colors.white, fontSize: 13)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Padding(padding: const EdgeInsets.only(top: 1), child: Text(text, style: AppText.body.copyWith(fontSize: 15, height: 1.6)))),
        ]),
      );
}

/// إفصاح Google Play الإلزامي (Prominent Disclosure) قبل إذن RECEIVE_SMS:
/// وش ينقرا، وليش، ومتى (حتى والتطبيق مقفل)، ووين يروح. ما يتقفل لحاله، والموافقة ضغطة صريحة.
class SmsDisclosureSheet extends StatelessWidget {
  const SmsDisclosureSheet({super.key, required this.english});
  final bool english;

  String _t(String ar, String en) => english ? en : ar;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: english ? TextDirection.ltr : TextDirection.rtl,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_t('تسمح لضماني يقرا الرسائل اللي توصلك؟', 'Let Damani read incoming messages?'), style: AppText.h2),
              const SizedBox(height: 8),
              Text(
                _t('ضماني يقرا رسائل SMS الجديدة اللي توصلك عشان يسجّل مشترياتك تلقائيًا، حتى لو التطبيق مقفل أو ما تستخدمه.',
                    'Damani reads new SMS messages you receive to log your purchases automatically, even when the app is closed or not in use.'),
                style: AppText.body.copyWith(fontSize: 15, height: 1.6),
              ),
              const SizedBox(height: 12),
              for (final (icon, s) in [
                (Icons.save_outlined, _t('ينحفظ من رسالة الشراء: المبلغ والمحل والتاريخ والتصنيف بس.', 'From a purchase message, only the amount, store, date and category are saved.')),
                (Icons.block_rounded, _t('رموز التحقق والحوالات ورسائل الناس تنترك وما ينحفظ منها شي.', 'Verification codes, transfers and personal messages are skipped, and nothing from them is saved.')),
                (Icons.cloud_outlined, _t('لو عندك حساب، المصروف ينحفظ في حسابك. نص الرسالة ما يطلع من جوالك.', 'If you have an account, the expense is saved to it. The message text never leaves your phone.')),
                (Icons.toggle_off_outlined, _t('ما نشاركها مع أحد، وتقدر توقفه متى ما تبي من نفس الصفحة.', 'We don’t share it with anyone, and you can turn this off on the same page at any time.')),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 20, color: AppColors.primary700),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s, style: AppText.body)),
                  ]),
                ),
              const SizedBox(height: 8),
              AppButton(_t('موافق', 'Agree'), onPressed: () => Navigator.of(context).pop(true)),
              const SizedBox(height: 8),
              AppButton(_t('لا، شكرًا', 'No, thanks'), kind: ButtonKind.outline, onPressed: () => Navigator.of(context).pop(false)),
            ]),
          ),
        ),
      );
}

// ─────────────────────────────── مشترك ───────────────────────────────

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote({required this.english, required this.ios, this.auto = false});
  final bool english, ios, auto;

  String _t(String ar, String en) => english ? en : ar;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.verified_user_outlined, size: 18, color: AppColors.primary700),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            auto
                ? _t('خصوصيتك: بدون إذنك ضماني ما يقرا ولا رسالة. ولو شغّلته، ما ينحفظ إلا المبلغ والمحل والتاريخ والتصنيف، بدون رقم البطاقة ولا الرصيد. والرسائل القديمة ما نقدر نشوفها.',
                    'Your privacy: without your permission Damani can’t read any message. When it’s on, only the amount, store, date and category are saved, never the card number or balance. Older messages can’t be seen.')
                : _t('خصوصيتك: ضماني ما يقدر يقرا رسائلك. أنت اللي تحدد وش يوصله، والرسالة تنقرا على جوالك، وما ينحفظ منها إلا المبلغ والمحل والتاريخ والتصنيف، بدون رقم البطاقة ولا الرصيد. ورموز التحقق والحوالات تنترك.',
                    'Your privacy: Damani can’t read your messages. You decide what it receives. Each message is read on your phone, and only the amount, store, date and category are saved, never the card number or balance. Verification codes and transfers are skipped.'),
            style: AppText.caption,
          ),
        ),
      ]);
}

/// زر «عربي | English» فوق الدليل.
class GuideLanguageSwitch extends StatelessWidget {
  const GuideLanguageSwitch({super.key, required this.english, required this.onChanged});
  final bool english;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget side(String name, bool en) {
      final on = english == en;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(en),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? AppColors.primaryFill : Colors.transparent, borderRadius: BorderRadius.circular(10)),
              child: Text(name, style: AppText.title.copyWith(fontSize: 14, color: on ? Colors.white : AppColors.textSecondary)),
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl, // مكان الزرين ثابت مهما كانت اللغة
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
        child: Row(children: [side('عربي', false), side('English', true)]),
      ),
    );
  }
}
