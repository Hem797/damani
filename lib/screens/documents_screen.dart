import 'package:flutter/material.dart';

import '../data/reminders.dart';
import '../data/store.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

/// «مواعيد وثائقي»: متى تنتهي الاستمارة والتأمين والإقامة وغيرها، وننبهه قبلها.
class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  Future<void> _edit(BuildContext context, [OfficialDoc? d]) => showSheet<void>(context, (_) => DocumentSheet(doc: d), tall: true);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final docs = store.docs;
              return Column(children: [
                TopBar(title: tr('مواعيد وثائقي', 'My documents'), subtitle: tr('ننبهك قبل ما تنتهي', 'We’ll remind you before they expire')),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      if (docs.isEmpty)
                        AppCard(
                          child: EmptyState(
                            icon: Icons.event_available_outlined,
                            title: tr('ما أضفت أي وثيقة للحين', 'No documents yet'),
                            sub: tr('أضف استمارتك أو إقامتك أو جوازك، وننبهك قبل الانتهاء بشهر وأسبوع ويوم', 'Add your car registration, Iqama or passport and we’ll remind you a month, a week and a day before'),
                          ),
                        ),
                      for (final d in docs) _tile(context, d),
                      const SizedBox(height: 8),
                      Text(tr('نحفظ نوع الوثيقة وتاريخها بس. ما نطلب رقمها ولا صورتها.', 'We only save the document type and date. We never ask for its number or a photo.'), textAlign: TextAlign.center, style: AppText.caption),
                    ],
                  ),
                ),
                BottomActionBar(child: AppButton(tr('إضافة وثيقة', 'Add document'), icon: Icons.add_rounded, onPressed: () => _edit(context))),
              ]);
            },
          ),
        ),
      );

  Widget _tile(BuildContext context, OfficialDoc d) {
    final (tone, color) = switch (d.status) {
      WarrantyStatus.expired => (Tone.danger, AppColors.dangerText),
      WarrantyStatus.expiring => (Tone.warning, AppColors.warningText),
      _ => (Tone.primary, AppColors.textSecondary),
    };
    final left = d.daysLeft <= 60 ? daysWord(d.daysLeft) : monthsWord((d.daysLeft / 30.4).floor());
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: () => _edit(context, d),
        child: Row(children: [
          ProductTile(icon: d.icon, tone: tone, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label(d.kind), style: AppText.title),
              Text(fmtDate(d.expires), style: AppText.caption),
            ]),
          ),
          const SizedBox(width: 8),
          Text(
            d.daysLeft < 0 ? tr('منتهية', 'Expired') : d.daysLeft == 0 ? tr('اليوم', 'Today') : tr('باقي $left', '$left left'),
            style: AppText.captionMedium.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ]),
      ),
    );
  }
}

/// إضافة وثيقة أو تعديل تاريخها أو حذفها.
class DocumentSheet extends StatefulWidget {
  const DocumentSheet({super.key, this.doc});
  final OfficialDoc? doc;
  @override
  State<DocumentSheet> createState() => _DocumentSheetState();
}

class _DocumentSheetState extends State<DocumentSheet> {
  late String? _kind = widget.doc?.kind;
  late DateTime? _date = widget.doc?.expires;

  Future<void> _pick() async {
    final first = DateTime(today.year - 1), last = DateTime(today.year + 15, 12, 31);
    final now = _date ?? today;
    final d = await showDatePicker(context: context, initialDate: now.isBefore(first) ? first : now.isAfter(last) ? last : now, firstDate: first, lastDate: last);
    if (d != null && mounted) setState(() => _date = d);
  }

  void _save() {
    store.saveDoc(OfficialDoc(id: widget.doc?.id ?? store.newId(), kind: _kind!, expires: _date!));
    Reminders.requestPermission();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.doc;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d == null ? tr('وثيقة جديدة', 'New document') : tr('تعديل الموعد', 'Edit date'), style: AppText.h3),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final k in OfficialDoc.kinds) SelectChip(label(k), selected: _kind == k, onTap: () => setState(() => _kind = k)),
          ]),
          const SizedBox(height: 12),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: AppColors.border)),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pick,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Icon(Icons.event_outlined, size: 20, color: AppColors.textTertiary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(tr('تاريخ الانتهاء', 'Expiry date'), style: AppText.bodyMedium)),
                  if (_date != null) Text(fmtDate(_date!), style: AppText.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(tr('بالميلادي. لو وثيقتك بالهجري تلقى التاريخ الميلادي في أبشر.', 'Use the Gregorian date. If yours shows a Hijri date, you’ll find the Gregorian one in Absher.'), style: AppText.caption),
          const SizedBox(height: 16),
          AppButton(tr('حفظ', 'Save'), icon: Icons.check_rounded, onPressed: _kind == null || _date == null ? null : _save),
          if (d != null) ...[
            const SizedBox(height: 8),
            AppButton(tr('حذف', 'Delete'), kind: ButtonKind.ghost, icon: Icons.delete_outline_rounded, height: 46, onPressed: () {
              store.removeDoc(d.id);
              Navigator.of(context).pop();
            }),
          ],
        ]),
      ),
    );
  }
}
