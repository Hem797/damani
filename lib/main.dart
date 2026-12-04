import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/demo_data.dart';
import 'screens/auth_screens.dart';
import 'screens/flow_screens.dart';
import 'screens/main_shell.dart';
import 'screens/product_screens.dart';
import 'screens/splash_onboarding.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  runApp(const DamaniApp());
}

/// أسماء الشاشات (المسارات) في التطبيق.
class Routes {
  Routes._();
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const otp = '/otp';
  static const home = '/home';
  static const invoices = '/invoices';
  static const stats = '/stats';
  static const profile = '/profile';
  static const addSheet = '/add';
  static const scan = '/scan';
  static const invoiceForm = '/invoice-form';
  static const success = '/success';
  static const details = '/details';
  static const detailsNew = '/details-new';
  static const claim = '/claim';
  static const tracking = '/tracking';
  static const notifications = '/notifications';
}

class DamaniApp extends StatelessWidget {
  const DamaniApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ضماني',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        onGenerateRoute: _route,
      );

  static Route<dynamic> _route(RouteSettings s) {
    Widget page;
    switch (s.name) {
      case Routes.splash:
        page = const SplashScreen();
      case Routes.onboarding:
        page = const OnboardingScreen();
      case Routes.login:
        page = const LoginScreen();
      case Routes.otp:
        page = const OtpScreen();
      case Routes.home:
        page = MainShell(initialTab: 0, showAddedSnack: s.arguments == true);
      case Routes.invoices:
        page = const MainShell(initialTab: 1);
      case Routes.stats:
        page = const MainShell(initialTab: 2);
      case Routes.profile:
        page = const MainShell(initialTab: 3);
      case Routes.addSheet:
        page = const MainShell(initialTab: 0, openAddSheet: true);
      case Routes.scan:
        page = const ScanScreen();
      case Routes.invoiceForm:
        page = const InvoiceFormScreen();
      case Routes.success:
        page = const SuccessScreen();
      case Routes.details:
        page = ProductDetailsScreen(product: s.arguments is Product ? s.arguments as Product : DemoData.washer);
      case Routes.detailsNew:
        page = const ProductDetailsScreen(product: DemoData.monitor, isNew: true);
      case Routes.claim:
        page = const ClaimScreen();
      case Routes.tracking:
        page = const TrackingScreen();
      case Routes.notifications:
        page = const NotificationsScreen();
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
