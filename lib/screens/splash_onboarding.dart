import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

// ─────────────────────────────── شاشة البداية ───────────────────────────────

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 2000), _next);
  }

  void _next() {
    // ننتقل فقط إذا كانت شاشة البداية هي الظاهرة (مثلًا لا ننتقل لو فُتح رابط مباشر لشاشة أخرى)
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pushReplacementNamed(store.loggedIn ? Routes.home : store.onboarded ? Routes.login : Routes.onboarding);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GestureDetector(
          onTap: _next,
          child: StatusBar.onDark(child: Container(
            decoration: const BoxDecoration(gradient: AppColors.brandGradient),
            child: Stack(children: [
              Positioned(left: -120, top: -90, child: _circle(340, Colors.white.withValues(alpha: 0.06))),
              Positioned(right: -130, bottom: -80, child: _circle(320, Colors.white.withValues(alpha: 0.05))),
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(34),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: const ShieldLogo(size: 84, white: true),
                  ),
                  const SizedBox(height: 18),
                  Text(tr('ضماني', 'Damani'), style: AppText.display.copyWith(fontSize: 40, height: 1.4, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(tr('لا فاتورة تضيع.. ولا ضمان يفوتك', 'Never lose an invoice. Never miss a warranty.'), style: AppText.bodyMedium.copyWith(fontSize: 15, color: Colors.white.withValues(alpha: 0.85))),
                ]),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 70,
                child: Column(children: [
                  const _LoadingDots(),
                  const SizedBox(height: 14),
                  Text(tr('الإصدار 1.0', 'Version 1.0'), style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: 0.6))),
                ]),
              ),
            ]),
          )),
        ),
      );

  Widget _circle(double s, Color c) => Container(width: s, height: s, decoration: BoxDecoration(color: c, shape: BoxShape.circle));
}

class _LoadingDots extends StatefulWidget {
  const _LoadingDots();
  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final active = (_c.value * 3).floor() % 3;
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == active ? 22 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: i == active ? 1 : 0.4), borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          );
        },
      );
}

// ─────────────────────────────── التعريف ───────────────────────────────

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pc = PageController();
  int _i = 0;
  static List<(String, String)> get _pages => [
    (tr('كل فواتيرك في مكان واحد', 'All your invoices in one place'), tr('امسح رمز QR في فاتورتك، ويحفظ ضماني بياناتها تلقائيًا خلال ثوانٍ — بلا أوراق ولا حبر يبهت.', 'Scan the QR code on your invoice and Damani saves its details in seconds — no paper, no fading ink.')),
    (tr('ما يفوتك ضمان بعد اليوم', 'Never miss a warranty again'), tr('نحسب تاريخ انتهاء كل ضمان، وننبّهك قبلها بوقت كافٍ عشان تستفيد من حقك في الصيانة المجانية.', 'We work out when each warranty ends and remind you in good time, so you can use your right to free repairs.')),
    (tr('اعرف وين تروح فلوسك', 'See where your money goes'), tr('إحصائيات واضحة لمصروفك حسب الشهر والفئة والمتجر، والضريبة اللي دفعتها خلال السنة.', 'Clear stats on your spending by month, category and store, plus the VAT you paid this year.')),
  ];

  void _login() {
    store.finishOnboarding();
    Navigator.of(context).pushReplacementNamed(Routes.login);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  const ShieldLogo(size: 26),
                  const SizedBox(width: 8),
                  Text(tr('ضماني', 'Damani'), style: AppText.title.copyWith(color: AppColors.primary700)),
                  const Spacer(),
                  if (_i < 2)
                    OutlinedButton(
                      onPressed: _login,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.surface,
                        side: BorderSide(color: AppColors.border),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: Text(tr('تخطي', 'Skip'), style: AppText.captionMedium),
                    ),
                ]),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pc,
                itemCount: 3,
                onPageChanged: (i) => setState(() => _i = i),
                // الرسمة تصغر على الجوالات القصيرة، والنص ينسحب لو الخط كبير
                itemBuilder: (_, i) => LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: Column(children: [
                      SizedBox(height: box.maxHeight < 420 ? 12 : 34),
                      SizedBox(
                        height: (box.maxHeight * 0.5).clamp(150.0, 270.0),
                        child: FittedBox(child: SizedBox(width: 360, height: 270, child: Center(child: [const _IlloScan(), const _IlloReminder(), const _IlloStats()][i]))),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 22, 28, 12),
                        child: Column(children: [
                          Text(_pages[i].$1, style: AppText.h1, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          Text(_pages[i].$2, style: AppText.body.copyWith(fontSize: 15, height: 25 / 15, color: AppColors.textSecondary), textAlign: TextAlign.center),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var k = 0; k < 3; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: k == _i ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(color: k == _i ? AppColors.primary600 : AppColors.primary200, borderRadius: BorderRadius.circular(4)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
              child: AppButton(
                _i < 2 ? tr('التالي', 'Next') : tr('ابدأ الآن', 'Get started'),
                icon: _i < 2 ? null : Icons.arrow_forward_rounded,
                onPressed: () => _i < 2 ? _pc.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic) : _login(),
              ),
            ),
          ]),
        ),
      );
}

/// حاوية الرسومات: دائرة خلفية + حلقة رفيعة، وتُرسم العناصر بإحداثيات ثابتة (360 عرض).
class _IlloFrame extends StatelessWidget {
  const _IlloFrame({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ExcludeSemantics( // رسمة زينة: الشرح في العنوان والنص تحتها
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 360,
          height: 270,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 55, top: 10, child: Container(width: 250, height: 250, decoration: BoxDecoration(color: AppColors.primary50, shape: BoxShape.circle))),
            Positioned(
              left: 33,
              top: -12,
              child: Container(width: 294, height: 294, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.primary100, width: 1.5))),
            ),
            ...children,
          ]),
        ),
      ));
}

Widget _floatCard({required double left, required double top, required double width, required Widget child}) => Positioned(
      left: left,
      top: top,
      width: width,
      child: Directionality(
        textDirection: Lang.en ? TextDirection.ltr : TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.card),
          child: child,
        ),
      ),
    );

class _IlloScan extends StatelessWidget {
  const _IlloScan();
  @override
  Widget build(BuildContext context) => _IlloFrame(children: [
        Positioned(
          left: 112,
          top: 22,
          child: Container(
            width: 136,
            height: 236,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: AppColors.textPrimary, borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x4010201D), blurRadius: 30, offset: Offset(0, 16))]),
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFF1A2B28), borderRadius: BorderRadius.circular(18)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(children: [
                    Positioned.fill(child: CustomPaint(painter: CornersPainter(len: 18))),
                    Center(child: Container(color: Colors.white, padding: const EdgeInsets.all(3), child: QrImageView(data: DemoData.zatcaQr(), size: 66, padding: EdgeInsets.zero))),
                  ]),
                ),
                const SizedBox(height: 10),
                Text(tr('جارِ القراءة...', 'Reading...'), textDirection: Lang.en ? TextDirection.ltr : TextDirection.rtl, style: AppText.caption.copyWith(fontSize: 10, color: Colors.white.withValues(alpha: 0.75))),
              ]),
            ),
          ),
        ),
        _floatCard(left: 20, top: 58, width: 132, child: Row(children: [
          const ProductTile(icon: Icons.storefront_outlined, size: 32, radius: 10),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('عالم التقنية', 'Tech World'), style: AppText.label), Text(tr('المتجر', 'Store'), style: AppText.caption.copyWith(fontSize: 10, height: 1.4, color: AppColors.textTertiary))])),
        ])),
        _floatCard(left: 212, top: 170, width: 128, child: Row(children: [
          const ProductTile(icon: Icons.payments_outlined, tone: Tone.gold, size: 32, radius: 10),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Money(1149, size: 12, currencySize: 9), Text(tr('الإجمالي', 'Total'), style: AppText.caption.copyWith(fontSize: 10, height: 1.4, color: AppColors.textTertiary))])),
        ])),
        Positioned(
          left: 220,
          top: 40,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.success500, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3), boxShadow: AppShadows.float),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 26),
          ),
        ),
      ]);
}

class _IlloReminder extends StatelessWidget {
  const _IlloReminder();
  @override
  Widget build(BuildContext context) => _IlloFrame(children: [
        Positioned(
          left: 96,
          top: 40,
          width: 168,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x2410201D), blurRadius: 30, offset: Offset(0, 14))]),
            child: Column(children: [
              Container(height: 44, color: AppColors.primary600, alignment: Alignment.center, child: Text(tr('نوفمبر 2026', 'November 2026'), style: AppText.title.copyWith(fontSize: 13, color: Colors.white))),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 16),
                child: Column(children: [
                  Text('25', style: AppText.display.copyWith(fontSize: 46, height: 1.2)),
                  Text(tr('انتهاء الضمان', 'Warranty ends'), style: AppText.captionMedium.copyWith(color: AppColors.warningText)),
                ]),
              ),
            ]),
          ),
        ),
        Positioned(
          left: 222,
          top: 18,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.gold500,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x73F2B441), blurRadius: 20, offset: Offset(0, 10))],
            ),
            child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 30),
          ),
        ),
        _floatCard(left: 22, top: 186, width: 196, child: Row(children: [
          const ProductTile(icon: Icons.local_laundry_service_outlined, tone: Tone.warning, size: 34, radius: 11),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('ضمان الغسالة ينتهي', 'Washer warranty ends'), style: AppText.label),
            Text(tr('بعد 8 أيام', 'in 8 days'), style: AppText.label.copyWith(color: AppColors.warningText)),
          ])),
        ])),
      ]);
}

class _IlloStats extends StatelessWidget {
  const _IlloStats();
  @override
  Widget build(BuildContext context) {
    const bars = [46.0, 78.0, 58.0, 104.0, 70.0, 128.0];
    return _IlloFrame(children: [
      Positioned(
        left: 72,
        top: 36,
        width: 216,
        height: 196,
        child: Directionality(
          textDirection: Lang.en ? TextDirection.ltr : TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x2410201D), blurRadius: 30, offset: Offset(0, 14))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Text(tr('مصروفك الشهري', 'Monthly spending'), style: AppText.label.copyWith(color: AppColors.textSecondary)), const Spacer(), Icon(Icons.more_horiz_rounded, size: 18, color: AppColors.textTertiary)]),
              Money(25557, size: 18, currencySize: 11),
              const SizedBox(height: 6),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < bars.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: Container(height: bars[i] * 0.78, decoration: BoxDecoration(color: i == bars.length - 1 ? AppColors.primary600 : AppColors.primary100, borderRadius: BorderRadius.circular(6)))),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 26,
        top: 20,
        child: Container(
          width: 70,
          height: 70,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle, boxShadow: AppShadows.card),
          child: CustomPaint(painter: DonutPainter([(0.46, AppColors.primary600), (0.34, AppColors.gold500), (0.2, AppColors.chartIndigo)], stroke: 10, gap: 0.04)),
        ),
      ),
      _floatCard(left: 212, top: 196, width: 126, child: Row(children: [
        const ProductTile(icon: Icons.savings_outlined, tone: Tone.gold, size: 32, radius: 10),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('الضريبة', 'VAT'), style: AppText.caption.copyWith(fontSize: 10, height: 1.4, color: AppColors.textTertiary)), Money(3333, size: 12, currencySize: 9)])),
      ])),
    ]);
  }
}
