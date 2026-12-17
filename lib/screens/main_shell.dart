import 'package:flutter/material.dart';

import '../data/reminders.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import 'add_invoice.dart';
import 'expenses_screen.dart';
import 'home_tab.dart';
import 'invoices_tab.dart';
import 'profile_tab.dart';
import 'stats_tab.dart';

/// الهيكل الرئيسي: أربعة أقسام + زر إضافة في المنتصف.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0, this.openAddSheet = false, this.addedProductId});
  final int initialTab;
  final bool openAddSheet;

  /// إذا وصلنا من شاشة «تم الحفظ» نعرض رسالة مع زر لفتح الفاتورة.
  final String? addedProductId;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // نطلب إذن التنبيهات بعد أول فاتورة حقيقية، مو أول ما يفتح التطبيق (إرشادات أبل وقوقل: اطلب الإذن وقت الحاجة)
      if (!store.isDemo && store.products.isNotEmpty) Reminders.requestPermission();
      final fromNotification = Reminders.launchPayload;
      if (fromNotification != null) {
        Reminders.launchPayload = null;
        openReminder(Navigator.of(context), fromNotification);
      }
      if (widget.openAddSheet) showAddInvoiceSheet(context);
      checkBankInbox(context);
      final id = widget.addedProductId;
      if (id != null) {
        final reminders = store.byId(id)?.reminders.isNotEmpty ?? false;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF5EE6A0), size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(reminders ? tr('تم حفظ الفاتورة وجدولة التنبيهات', 'Invoice saved and reminders set') : tr('تم حفظ الفاتورة', 'Invoice saved'))),
          ]),
          action: SnackBarAction(label: tr('عرض', 'View'), textColor: const Color(0xFF5EE6A0), onPressed: () => Navigator.of(context).pushNamed(Routes.details, arguments: id)),
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        ));
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: IndexedStack(index: _tab, children: [
          HomeTab(onTab: (i) => setState(() => _tab = i)),
          const InvoicesTab(),
          const StatsTab(),
          const ProfileTab(),
        ]),
        bottomNavigationBar: _BottomNav(current: _tab, onTab: (i) => setState(() => _tab = i), onAdd: () => showAddInvoiceSheet(context)),
      );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.current, required this.onTab, required this.onAdd});
  final int current;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;
  static List<(IconData, IconData, String)> get _items => [
    (Icons.home_outlined, Icons.home_rounded, tr('الرئيسية', 'Home')),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, tr('فواتيري', 'Invoices')),
    (Icons.insights_outlined, Icons.insights_rounded, tr('الإحصائيات', 'Stats')),
    (Icons.person_outline_rounded, Icons.person_rounded, tr('حسابي', 'Profile')),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    Widget tab(int i) {
      final on = i == current;
      final it = _items[i];
      return Expanded(
        child: InkResponse(
          onTap: () => onTab(i),
          radius: 32,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 30,
              decoration: BoxDecoration(color: on ? AppColors.primary100 : Colors.transparent, borderRadius: BorderRadius.circular(15)),
              child: Icon(on ? it.$2 : it.$1, size: 22, color: on ? AppColors.primary700 : AppColors.textTertiary),
            ),
            const SizedBox(height: 3),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(it.$3, style: AppText.label.copyWith(fontSize: 11, height: 14 / 11, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? AppColors.primary700 : AppColors.textTertiary)),
              ),
            ),
          ]),
        ),
      );
    }

    return SizedBox(
      height: 104 + bottom,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Positioned.fill(
          top: 20,
          child: Container(
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(22)), boxShadow: AppShadows.nav),
            padding: EdgeInsets.fromLTRB(8, 6, 8, bottom + 16),
            child: Row(children: [tab(0), tab(1), const SizedBox(width: 64), tab(2), tab(3)]),
          ),
        ),
        Positioned(
          top: 0,
          child: Semantics(
            button: true,
            label: tr('إضافة فاتورة', 'Add invoice'),
            child: GestureDetector(
              onTap: onAdd,
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(gradient: AppColors.buttonGradient, shape: BoxShape.circle, boxShadow: AppShadows.float, border: Border.all(color: Colors.white, width: 4)),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
