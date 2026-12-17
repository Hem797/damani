/// المزايا المجانية والمزايا اللي بتصير للمشتركين لاحقًا.
///
/// حاليًا **كل شي مجاني** ([allFree] = true): ما فيه قفل ولا دفع.
/// لما يجهز الاشتراك: نخلي [allFree] = false، والمزايا اللي [paid] لها true تحتاج [isPremium].
///
/// ⚠️ [isPremium] على الجوال بس، فما يحمي شي فعليًا. أول ما يجي الدفع لازم السيرفر يتحقق من الاشتراك
/// (مثلًا custom claim في توكن Firebase تنفحص في القواعد) — القاعدة 6: لا تثق بالتطبيق.
library;

enum Feature {
  saveInvoices(paid: false),
  returnAlert(paid: false),
  cloudBackup(paid: true),
  spendingReport(paid: true),
  resalePage(paid: true),
  emailImport(paid: true),
  bankSms(paid: true),
  subscriptions(paid: true),
  monthSummary(paid: true);

  const Feature({required this.paid});

  /// للمشتركين (لما يتفعّل الاشتراك).
  final bool paid;
}

class Premium {
  Premium._();

  /// كل المزايا مفتوحة للكل الحين.
  static const allFree = true;

  /// هل المستخدم مشترك؟ (بدون دفع للحين — ينضبط من السيرفر لاحقًا)
  static bool isPremium = false;

  static bool canUse(Feature f) => allFree || !f.paid || isPremium;
}
