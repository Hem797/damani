import AppIntents
import Foundation

/// صندوق مؤقت لرسائل البنك: «الاختصارات» تكتب فيه، وضماني يقراه ويمسحه أول ما يفتح (lib/data/bank_sms.dart → BankInbox).
/// نفس مكان shared_preferences (UserDefaults.standard ومفتاح يبدأ بـ flutter.). كله على الجوال، ولا شي يطلع للنت من هنا.
enum BankInboxStore {
  static let key = "flutter.damani.pendingSms"
  static let maxPending = 50
  static let maxLength = 1000
  private static let lock = NSLock()

  /// يرجّع false لو الصندوق مليان (ضماني ما انفتح من زمان).
  @discardableResult
  static func append(_ text: String) -> Bool {
    let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    guard !clean.isEmpty else { return false }
    lock.lock()
    defer { lock.unlock() }
    let defaults = UserDefaults.standard
    var list: [Any] = []
    if let raw = defaults.string(forKey: key), let data = raw.data(using: .utf8),
       let old = try? JSONSerialization.jsonObject(with: data) as? [Any] {
      list = old
    }
    guard list.count < maxPending else { return false }
    // الوقت: لو الرسالة ما فيها تاريخ، وضماني ما انفتح إلا بعد أيام
    list.append(["t": clean, "at": Int(Date().timeIntervalSince1970 * 1000)])
    guard let data = try? JSONSerialization.data(withJSONObject: list),
          let json = String(data: data, encoding: .utf8) else { return false }
    defaults.set(json, forKey: key)
    return true
  }
}

/// يقرر هل الرسالة شراء من بنك، قبل ما ينحفظ منها أي شي (رموز التحقق والحوالات تنترك).
/// نفس كلمات lib/data/bank_sms.dart بالحرف (test/native_security_test.dart يتأكد إنهم متطابقين).
enum BankMessageFilter {
  static let ignore = #"رمز\s*(?:التحقق|التفعيل|الدخول|سري)|كلمة\s*(?:المرور|السر)|\bOTP\b|verification|one[- ]time|حوال|تحويل|transfer|إيداع|ايداع|deposit|راتب|salary|استرداد|مسترد|refund|reversal|عكس\s*عملية|مرفوض|رفض|declined|غير\s*كاف|insufficient|سحب\s*نقدي|cash\s*withdrawal|\bATM\b|صراف"#
  static let purchase = #"شراء|مشتريات|purchase|\bPOS\b|نقاط\s*البيع|apple\s*pay|أبل\s*باي|ابل\s*باي|مدى\s*باي|mada\s*pay|سداد|مدفوعات|دفع|payment|paid|خصم\s*مبلغ|debited"#

  private static func has(_ pattern: String, _ text: String) -> Bool {
    text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
  }

  static func accepts(_ raw: String) -> Bool {
    guard raw.utf16.count <= BankInboxStore.maxLength * 4 else { return false }
    let text = raw.replacingOccurrences(of: #"[\p{Cc}\p{Cf}\u00A0]"#, with: " ", options: .regularExpression)
    return !has(ignore, text) && has(purchase, text) && has(#"\p{Nd}"#, text)
  }
}

/// إجراء في تطبيق «الاختصارات»: أتمتة «رسالة من البنك» ← هذا الإجراء.
/// يشتغل بالخلفية بدون ما يفتح التطبيق.
@available(iOS 16.0, *)
struct LogBankMessageIntent: AppIntent {
  static let title: LocalizedStringResource = "سجّل رسالة بنك في ضماني"
  static let description = IntentDescription("يسجّل رسالة الشراء من البنك كمصروف ويصنّفها. ما ينحفظ منها إلا المبلغ والمحل والتاريخ.")
  static let openAppWhenRun = false

  @Parameter(title: "نص الرسالة")
  var message: String

  /// يطلع كسطر واحد في «الاختصارات»: «سجّل [الرسالة] في ضماني» — تضغط على الكلمة الزرقا وتختار الرسالة.
  static var parameterSummary: some ParameterSummary {
    Summary("سجّل \(\.$message) في ضماني")
  }

  func perform() async throws -> some IntentResult {
    if BankMessageFilter.accepts(message) { BankInboxStore.append(message) }
    return .result()
  }
}
