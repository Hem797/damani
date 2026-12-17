import 'package:flutter/material.dart';

import '../data/month_summary.dart';
import '../data/share_card.dart';
import '../data/store.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// ملخص الشهر كبطاقة تتشارك صورة.
class MonthSummaryScreen extends StatefulWidget {
  const MonthSummaryScreen({super.key, required this.month});
  final DateTime month;
  @override
  State<MonthSummaryScreen> createState() => _MonthSummaryScreenState();
}

class _MonthSummaryScreenState extends State<MonthSummaryScreen> {
  final _card = GlobalKey();
  bool _hide = false, _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    await ShareCard.share(context, _card, name: 'damani-month');
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final summary = MonthSummary.of(store.expenses, widget.month);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('ملخص الشهر', 'Month in review')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (summary != null) Center(child: RepaintBoundary(key: _card, child: MonthSummaryCard(summary: summary, hideAmounts: _hide))),
                const SizedBox(height: 16),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _hide,
                    onChanged: (v) => setState(() => _hide = v),
                    title: Text(tr('إخفاء المبالغ', 'Hide amounts'), style: AppText.bodyMedium),
                    subtitle: Text(tr('تطلع النسب بس', 'Only percentages are shown'), style: AppText.caption),
                  ),
                ),
                const SizedBox(height: 12),
                Text(tr('الصورة ما فيها اسمك ولا أسماء المحلات.', 'The image doesn’t include your name or any store names.'), textAlign: TextAlign.center, style: AppText.caption),
              ],
            ),
          ),
          BottomActionBar(child: AppButton(tr('مشاركة الصورة', 'Share image'), icon: Icons.ios_share_rounded, loading: _busy, onPressed: summary == null ? null : _share)),
        ]),
      ),
    );
  }
}

/// البطاقة نفسها. ألوانها ثابتة عشان الصورة تطلع نفسها في الوضعين.
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({super.key, required this.summary, this.hideAmounts = false});
  final MonthSummary summary;
  final bool hideAmounts;

  /// أغمق من brandGradient: الخط الصغير الأبيض يبقى واضح عليه.
  static const _background = LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF0C6B5C), Color(0xFF064A40)]);

  @override
  Widget build(BuildContext context) {
    final s = summary;
    TextStyle style(double size, {FontWeight w = FontWeight.w500, double opacity = 1}) => TextStyle(fontFamily: AppText.title.fontFamily, fontSize: size, fontWeight: w, color: Colors.white.withValues(alpha: opacity), height: 1.35);
    final month = monthNames[s.month.month - 1];
    final before = monthNames[DateTime(s.month.year, s.month.month - 1).month - 1];
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(gradient: _background, borderRadius: BorderRadius.circular(26)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const ShieldLogo(size: 28, white: true),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('ضماني', 'Damani'), style: style(15, w: FontWeight.w700))),
            Text('$month ${s.month.year}', style: style(13)),
          ]),
          const SizedBox(height: 22),
          if (hideAmounts)
            Text(tr('وين راحت مصاريفي في $month', 'Where my money went in $month'), style: style(20, w: FontWeight.w700))
          else ...[
            Text(tr('صرفت في $month', 'Spent in $month'), style: style(13)),
            Text(tr('${fmt(s.total)} ر.س', '${fmt(s.total)} SAR'), style: style(36, w: FontWeight.w700)),
          ],
          if (s.change case final c?)
            Text(
              c == 0 ? tr('نفس $before', 'Same as $before') : c < 0 ? tr('أقل من $before بـ${-c}%', '${-c}% less than $before') : tr('أكثر من $before بـ$c%', '$c% more than $before'),
              style: style(14, w: FontWeight.w600),
            ),
          const SizedBox(height: 18),
          for (final (name, share) in s.top)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(children: [
                Row(children: [
                  Icon(ExpenseCategory.icon(name), size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text(label(name), style: style(14, w: FontWeight.w600))),
                  Text('${(share * 100).round()}%', style: style(14, w: FontWeight.w700)),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: share, minHeight: 7, color: Colors.white, backgroundColor: Colors.white.withValues(alpha: 0.2)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
