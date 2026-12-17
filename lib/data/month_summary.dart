import 'bank_sms.dart';

/// ملخص مصاريف شهر للمشاركة. ما فيه أسماء المحلات ولا اسم المستخدم (القاعدة 13).
class MonthSummary {
  const MonthSummary._(this.month, this.total, this.top, this.change);
  final DateTime month;
  final double total;

  /// أكبر ثلاث فئات: الاسم ونسبتها (0..1).
  final List<(String, double)> top;

  /// الفرق عن الشهر اللي قبله بالمية (سالب = أقل)، أو null لو ما فيه مصاريف قبله.
  final int? change;

  /// null لو الشهر بدون مصاريف.
  static MonthSummary? of(Iterable<Expense> expenses, DateTime month) {
    Iterable<Expense> within(DateTime m) => expenses.where((e) => e.date.year == m.year && e.date.month == m.month);
    double sum(Iterable<Expense> x) => x.fold(0.0, (s, e) => s + e.amount);
    final items = within(month).toList();
    if (items.isEmpty) return null;
    final total = sum(items), before = sum(within(DateTime(month.year, month.month - 1)));
    final byCategory = <String, double>{};
    for (final e in items) {
      byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amount;
    }
    final sorted = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return MonthSummary._(month, total, [for (final c in sorted.take(3)) (c.key, c.value / total)], before > 0 ? ((total - before) / before * 100).round() : null);
  }
}
