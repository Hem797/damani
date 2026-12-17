import 'bank_sms.dart';
import 'lang.dart';

/// اشتراك شهري لقيناه من المصاريف.
class Subscription {
  const Subscription({required this.key, required this.last, required this.next});

  /// اسم المحل بعد التطبيع (لـ «مو اشتراك»).
  final String key;

  /// آخر دفعة.
  final Expense last;
  final DateTime next;

  String get merchant => last.merchant;
  double get amount => last.amount;
}

/// يكشف الاشتراكات: نفس المحل ونفس المبلغ تقريبًا، كل شهر. الحساب كله على الجوال.
class Subscriptions {
  Subscriptions._();

  /// الفرق بين دفعتين شهريتين (فبراير 28 يوم، ويمكن تتأخر الرسالة أو تتقدم).
  static const _minGap = 25, _maxGap = 36;

  /// أقل من كذا فرق بالسعر = نفس الاشتراك (زيادة ضريبة أو باقة).
  static const _priceChange = 0.1;

  static List<Subscription> detect(Iterable<Expense> expenses, {DateTime? now, Set<String> hidden = const {}}) {
    final today = now ?? DateTime.now();
    final groups = <String, List<List<Expense>>>{}; // المحل ← مجموعات كل وحدة بسعر قريب
    for (final e in expenses.toList()..sort((a, b) => a.date.compareTo(b.date))) {
      if (e.merchant == Expense.unknownMerchant) continue;
      final prices = groups.putIfAbsent(ExpenseCategorizer.normalize(e.merchant), () => []);
      final same = prices.where((p) => (p.last.amount - e.amount).abs() <= p.last.amount * _priceChange).firstOrNull;
      same == null ? prices.add([e]) : same.add(e);
    }
    final out = <Subscription>[];
    for (final MapEntry(:key, value: prices) in groups.entries) {
      if (hidden.contains(key)) continue;
      for (final p in prices) {
        final count = _streak(p);
        final last = p.last;
        // محل معروف بالاشتراكات تكفيه دفعتين، وغيره ثلاث
        if (count < (last.category == 'فواتير واشتراكات' ? 2 : 3)) continue;
        if (_days(last.date, today) > _maxGap) continue; // وقف الاشتراك
        out.add(Subscription(key: key, last: last, next: _nextMonth(last.date)));
      }
    }
    return out..sort((a, b) => b.amount.compareTo(a.amount));
  }

  static double total(Iterable<Subscription> s) => s.fold(0.0, (t, x) => t + x.amount);

  /// كم دفعة شهرية ورا بعض لين آخر وحدة. شراء أقرب من شهر = محل يروح له عادي، مو اشتراك.
  static int _streak(List<Expense> p) {
    var n = 1;
    for (var i = p.length - 1; i > 0; i--) {
      final gap = _days(p[i - 1].date, p[i].date);
      if (gap < _minGap) return 0;
      if (gap > _maxGap) break;
      n++;
    }
    return n;
  }

  static int _days(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  /// نفس اليوم الشهر الجاي، أو آخر يوم فيه (31 يناير ← 28 فبراير).
  static DateTime _nextMonth(DateTime d) {
    final lastDay = DateTime(d.year, d.month + 2, 0).day;
    return DateTime(d.year, d.month + 1, d.day > lastDay ? lastDay : d.day);
  }

  /// «اشتراك واحد»، «اشتراكين»، «4 اشتراكات».
  static String countWord(int n) => tr(n == 1 ? 'اشتراك واحد' : n == 2 ? 'اشتراكين' : n <= 10 ? '$n اشتراكات' : '$n اشتراك', nEn(n, 'subscription'));
}
