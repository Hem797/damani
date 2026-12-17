import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/auto_sms.dart';
import 'data/cloud.dart';
import 'data/device.dart';
import 'data/image_backup.dart';
import 'data/lock.dart';
import 'data/reminders.dart';
import 'data/store.dart';
import 'screens/auth_screens.dart';
import 'screens/claim_screens.dart';
import 'screens/documents_screen.dart';
import 'screens/email_import_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/invoice_form_screen.dart';
import 'screens/main_shell.dart';
import 'screens/month_summary_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/product_screens.dart';
import 'screens/resale_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/splash_onboarding.dart';
import 'screens/subscriptions_screen.dart';
import 'screens/success_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  // أول مرة يفتح التطبيق: نمشي على لغة الجوال. واللي يستخدمه من قبل يبقى عربي لين يغيّرها من «حسابي»
  if (!store.languageChosen) store.setLanguage(!store.onboarded && !store.loggedIn && WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'en' ? 'en' : 'ar');
  await tidyFiles();
  await Cloud.instance.init();
  await Reminders.init();
  Reminders.onOpen = (payload) {
    if (navigatorKey.currentState case final nav?) openReminder(nav, payload);
  };
  void reschedule() => Reminders.reschedule(store.products, store.docs);
  reschedule();
  store.addListener(reschedule);
  runApp(const DamaniApp());
}

/// أول ما يفتح: يصلّح مسارات الصور، ويمسح الصور اللي ما لها فاتورة والملفات المؤقتة من آخر مرة.
Future<void> tidyFiles() async {
  try {
    store.tidyAttachments(await ImageFiles.attachmentsDir());
  } catch (e) {
    debugPrint('tidyFiles failed: ${e.runtimeType}'); // التنظيف ما يوقف فتح التطبيق أبد
  }
  await Device.cleanTemp();
}

final navigatorKey = GlobalKey<NavigatorState>();

/// الشاشات تزبط على الجوالات الصغيرة والكبيرة:
/// - حجم الخط من إعدادات الجوال يتطبّق، بس بحدود (0.85–1.3) عشان ما تنكسر الشاشات.
/// - على الشاشات العريضة (آيباد أو جوال بالعرض) المحتوى يبقى بعرض جوال كبير في النص بدل ما يتمطط.
class ResponsiveFrame extends StatelessWidget {
  const ResponsiveFrame({super.key, required this.child});
  final Widget child;
  static const maxWidth = 600.0;
  static const minText = 0.85, maxText = 1.3;

  @override
  Widget build(BuildContext context) {
    final framed = MediaQuery.withClampedTextScaling(minScaleFactor: minText, maxScaleFactor: maxText, child: child);
    final width = MediaQuery.sizeOf(context).width;
    if (width <= maxWidth) return framed;
    final side = (width - maxWidth) / 2;
    final mq = MediaQuery.of(context);
    return ColoredBox(
      color: AppColors.muted,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            data: mq.copyWith(
              size: Size(maxWidth, mq.size.height),
              padding: mq.padding.copyWith(left: (mq.padding.left - side).clamp(0, double.infinity), right: (mq.padding.right - side).clamp(0, double.infinity)),
              viewPadding: mq.viewPadding.copyWith(left: (mq.viewPadding.left - side).clamp(0, double.infinity), right: (mq.viewPadding.right - side).clamp(0, double.infinity)),
            ),
            child: framed,
          ),
        ),
      ),
    );
  }
}

/// ضغط على تنبيه: مسار شاشة (الميزانية أو الوثائق)، أو رقم منتج.
void openReminder(NavigatorState nav, String payload) =>
    payload == Routes.expenses || payload == Routes.documents ? nav.pushNamed(payload) : nav.pushNamed(Routes.details, arguments: payload);

/// أسماء الشاشات (المسارات) في التطبيق.
class Routes {
  Routes._();
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const privacy = '/privacy';
  static const home = '/home';
  static const invoices = '/invoices';
  static const stats = '/stats';
  static const profile = '/profile';
  static const addSheet = '/add';
  static const scan = '/scan';
  static const invoiceForm = '/invoice-form';
  static const success = '/success';
  static const details = '/details';
  static const claim = '/claim';
  static const tracking = '/tracking';
  static const notifications = '/notifications';
  static const resale = '/resale';
  static const emailImport = '/email-import';
  static const expenses = '/expenses';
  static const subscriptions = '/subscriptions';
  static const monthSummary = '/month-summary';
  static const documents = '/documents';
}

class DamaniApp extends StatefulWidget {
  const DamaniApp({super.key});
  @override
  State<DamaniApp> createState() => _DamaniAppState();
}

class _DamaniAppState extends State<DamaniApp> with WidgetsBindingObserver {
  late bool _dark = _wantDark();
  bool _en = Lang.en;

  bool _wantDark() => switch (store.themeMode) {
        'dark' => true,
        'light' => false,
        _ => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_sync);
    AutoSms.onArrived(_checkInbox);
    Device.onAccessDenied = _accessDenied;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.removeListener(_sync);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _sync();

  /// رجع للتطبيق: نرفع أي تعديل ما ارتفع (لو النت انقطع وهو برا).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Cloud.instance.onResume();
      _checkInbox();
    }
  }

  void _accessDenied(bool camera) {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    ScaffoldMessenger.of(ctx)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(camera ? tr('الكاميرا مو مسموحة لضماني', 'Damani isn’t allowed to use the camera') : tr('الصور مو مسموحة لضماني', 'Damani isn’t allowed to use your photos')),
        action: SnackBarAction(label: tr('الإعدادات', 'Settings'), onPressed: Device.openAppSettings),
      ));
  }

  void _checkInbox() {
    final ctx = navigatorKey.currentContext;
    if (ctx != null) checkBankInbox(ctx);
  }

  /// إذا تغير الوضع (فاتح/داكن) أو اللغة نعيد رسم كل الشاشات المفتوحة.
  void _sync() {
    final d = _wantDark();
    if (d == _dark && _en == Lang.en) return;
    if (_en != Lang.en) unawaited(Cloud.instance.setLanguage());
    setState(() {
      _dark = d;
      _en = Lang.en;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      (context as Element).visitChildren(mark);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: tr('ضماني', 'Damani'),
        navigatorKey: navigatorKey,
        // أيقونات شريط الحالة (الساعة والبطارية) عكس لون الخلفية. الشاشات اللي فوقها أخضر تحط StatusBar.light بنفسها
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: _dark ? StatusBar.light : StatusBar.dark,
          child: LockGate(child: ResponsiveFrame(child: child ?? const SizedBox.shrink())),
        ),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(_dark),
        locale: Locale(Lang.code),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        onGenerateRoute: _route,
      );

  /// رقم المنتج من الوسيط، أو أول منتج (للروابط المباشرة في نسخة المتصفح).
  static String _id(Object? a) => a is String ? a : (store.expiringSoon.isNotEmpty ? store.expiringSoon.first.id : (store.products.isEmpty ? '' : store.products.first.id));

  static Route<dynamic> _route(RouteSettings s) {
    Widget page;
    switch (s.name) {
      case Routes.splash:
        page = const SplashScreen();
      case Routes.onboarding:
        page = const OnboardingScreen();
      case Routes.login:
        page = const LoginScreen();
      case Routes.privacy:
        page = const PrivacyScreen();
      case Routes.home:
        page = MainShell(initialTab: 0, addedProductId: s.arguments is String ? s.arguments as String : null);
      case Routes.invoices:
        page = const MainShell(initialTab: 1);
      case Routes.stats:
        page = const MainShell(initialTab: 2);
      case Routes.profile:
        page = const MainShell(initialTab: 3);
      case Routes.addSheet:
        page = const MainShell(initialTab: 0, openAddSheet: true);
      case Routes.scan:
        page = ScanScreen(photoMode: s.arguments == true);
      case Routes.invoiceForm:
        page = InvoiceFormScreen(draft: s.arguments is InvoiceDraft ? s.arguments as InvoiceDraft : null);
      case Routes.success:
        page = SuccessScreen(productId: _id(s.arguments));
      case Routes.details:
        page = ProductDetailsScreen(productId: _id(s.arguments));
      case Routes.claim:
        page = ClaimScreen(productId: _id(s.arguments));
      case Routes.tracking:
        page = TrackingScreen(claimId: s.arguments is String ? s.arguments as String : (store.claims.isEmpty ? '' : store.claims.last.id));
      case Routes.notifications:
        page = const NotificationsScreen();
      case Routes.expenses:
        page = const ExpensesScreen();
      case Routes.subscriptions:
        page = const SubscriptionsScreen();
      case Routes.monthSummary:
        page = MonthSummaryScreen(month: s.arguments is DateTime ? s.arguments as DateTime : today);
      case Routes.documents:
        page = const DocumentsScreen();
      case Routes.emailImport:
        page = const EmailImportScreen();
      case Routes.resale:
        page = ResaleScreen(productId: _id(s.arguments));
      default:
        page = const SplashScreen();
    }
    if (s.name == Routes.home || s.name == Routes.onboarding || s.name == Routes.success) {
      return PageRouteBuilder(
        settings: s,
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      );
    }
    return MaterialPageRoute(settings: s, builder: (_) => page);
  }
}
