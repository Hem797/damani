import 'package:flutter/material.dart';

import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0;

  bool _inTab(AppNotice n) => switch (_tab) {
        1 => n.kind == NoticeKind.warranty || n.kind == NoticeKind.document,
        2 => n.kind == NoticeKind.invoice || n.kind == NoticeKind.report || n.kind == NoticeKind.budget,
        3 => n.kind == NoticeKind.claim,
        _ => true,
      };

  void _open(AppNotice n) {
    store.markRead([n]);
    if (n.productId != null) {
      Navigator.of(context).pushNamed(Routes.details, arguments: n.productId);
    } else if (n.claimId != null) {
      Navigator.of(context).pushNamed(Routes.tracking, arguments: n.claimId);
    } else if (n.kind == NoticeKind.budget) {
      Navigator.of(context).pushNamed(Routes.expenses);
    } else if (n.kind == NoticeKind.document) {
      Navigator.of(context).pushNamed(Routes.documents);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final all = store.notices;
    final list = all.where(_inTab).toList();
    final unread = store.unreadCount;
    final t = today;
    final groups = <String, List<AppNotice>>{};
    for (final n in list) {
      final diff = t.difference(dateOnly(n.time)).inDays;
      groups.putIfAbsent(diff <= 0 ? tr('اليوم', 'Today') : diff < 7 ? tr('هذا الأسبوع', 'This week') : tr('أقدم', 'Earlier'), () => []).add(n);
    }

    Widget item(AppNotice n) {
      final u = !store.isRead(n);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: u ? BorderSide.none : BorderSide(color: AppColors.border)),
          elevation: u ? 1 : 0,
          shadowColor: const Color(0x2210201D),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _open(n),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 44, height: 44, decoration: BoxDecoration(color: n.tone.bg, borderRadius: BorderRadius.circular(14)), child: Icon(n.icon, size: 22, color: n.tone.fg)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(n.title, style: AppText.title.copyWith(fontSize: 14, height: 20 / 14))),
                      if (u) Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.primary600, shape: BoxShape.circle)),
                    ]),
                    const SizedBox(height: 3),
                    Text(n.body, style: AppText.caption.copyWith(height: 19 / 12)),
                    const SizedBox(height: 3),
                    Text(dateOnly(n.time) == t ? fmtTime(n.time) : relativeDay(n.time), style: AppText.caption.copyWith(fontSize: 11, height: 16 / 11, color: AppColors.textTertiary)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          TopBar(title: tr('الإشعارات', 'Notifications'), actions: [
            Material(
              color: AppColors.primary50,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: unread == 0 ? null : () => store.markRead(all),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [Icon(Icons.done_all_rounded, size: 16, color: AppColors.primary700), const SizedBox(width: 4), Text(tr('قراءة الكل', 'Mark all read'), style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w600, color: AppColors.primary700))]),
                ),
              ),
            ),
          ]),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              children: [
                for (final (i, l) in [(0, tr('الكل', 'All')), (1, tr('الضمانات', 'Warranties')), (2, tr('الفواتير', 'Invoices')), (3, tr('طلبات الصيانة', 'Repairs'))]) ...[
                  SelectChip(l, count: i == 0 && unread > 0 ? unread : null, selected: _tab == i, onTap: () => setState(() => _tab = i)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(child: EmptyState(icon: Icons.notifications_none_rounded, title: tr('ما فيه إشعارات هنا', 'Nothing here yet'), sub: tr('بننبهك قبل انتهاء أي ضمان أو مهلة استرجاع', 'We’ll let you know before any warranty or return period ends')))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      for (final e in groups.entries) ...[
                        Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 10), child: Text(e.key, style: AppText.captionMedium.copyWith(fontWeight: FontWeight.w700))),
                        for (final n in e.value) item(n),
                      ],
                    ],
                  ),
          ),
        ]),
      ),
    );
  }
}
