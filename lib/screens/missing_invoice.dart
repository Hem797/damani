import 'package:flutter/material.dart';

import '../data/store.dart';
import '../main.dart';
import '../widgets/ui.dart';

/// تظهر إذا المنتج أو الطلب انحذف.
class MissingInvoice extends StatelessWidget {
  const MissingInvoice({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const TopBar(title: ''),
            Expanded(
              child: Center(
                child: EmptyState(
                  icon: Icons.search_off_rounded,
                  title: tr('ما لقينا هذي الفاتورة', 'We couldn’t find this invoice'),
                  sub: tr('يمكن انحذفت', 'It may have been deleted'),
                  action: tr('الرئيسية', 'Home'),
                  onAction: () => Navigator.of(context).pushNamedAndRemoveUntil(Routes.home, (_) => false),
                ),
              ),
            ),
          ]),
        ),
      );
}
