import 'package:flutter/material.dart';

import '../data/premium.dart';
import '../data/store.dart';
import '../data/subscriptions.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// «اشتراكاتك»: وش يتكرر كل شهر، وكم يطلع بالشهر والسنة، ومتى الدفعة الجاية.
class SubscriptionsScreen extends StatelessWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final items = Premium.canUse(Feature.subscriptions) ? store.subscriptions : const <Subscription>[];
              final total = Subscriptions.total(items);
              return Column(children: [
                TopBar(title: tr('اشتراكاتك', 'Your subscriptions'), subtitle: tr('من مصاريفك اللي تتكرر كل شهر', 'From expenses that repeat every month')),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                    children: [
                      if (items.isEmpty)
                        AppCard(
                          child: EmptyState(
                            icon: Icons.autorenew_rounded,
                            title: tr('ما لقينا اشتراكات', 'No subscriptions found'),
                            sub: tr('إذا تكرر نفس المبلغ من نفس المحل كل شهر، يطلع هنا', 'When the same amount repeats monthly at the same place, it shows up here'),
                          ),
                        )
                      else ...[
                        AppCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr('تدفع بالشهر', 'You pay each month'), style: AppText.caption),
                            Money(total, size: 28, currencySize: 13),
                            Text(tr('${fmt(total * 12)} ر.س بالسنة على ${Subscriptions.countWord(items.length)}', '${fmt(total * 12)} SAR a year on ${Subscriptions.countWord(items.length)}'), style: AppText.caption),
                          ]),
                        ),
                        const SizedBox(height: 12),
                        for (final s in items) _tile(s),
                        Text(tr('نحسبها من مصاريفك المسجلة بس. لإلغاء اشتراك، ألغه من الموقع أو التطبيق اللي اشتركت فيه.', 'Worked out from your logged expenses only. To cancel one, do it on the site or app you subscribed with.'), textAlign: TextAlign.center, style: AppText.caption),
                      ],
                    ],
                  ),
                ),
              ]);
            },
          ),
        ),
      );

  Widget _tile(Subscription s) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 4, 12),
          child: Row(children: [
            Icon(ExpenseCategory.icon(s.last.category), color: ExpenseCategory.color(s.last.category), size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.merchant, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                Text(tr('الدفعة الجاية تقريبًا ${fmtDateShort(s.next)}', 'Next payment around ${fmtDateShort(s.next)}'), style: AppText.caption),
              ]),
            ),
            const SizedBox(width: 8),
            Money(s.amount, size: 14, decimals: s.amount == s.amount.roundToDouble() ? 0 : 2),
            IconButton(
              tooltip: tr('مو اشتراك', 'Not a subscription'),
              onPressed: () => store.hideSubscription(s.key),
              icon: Icon(Icons.close_rounded, size: 20, color: AppColors.textTertiary),
            ),
          ]),
        ),
      );
}
