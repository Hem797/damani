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
    var list: [String] = []
    if let raw = defaults.string(forKey: key), let data = raw.data(using: .utf8),
       let old = try? JSONSerialization.jsonObject(with: data) as? [Any] {
      list = old.compactMap { $0 as? String }
    }
    guard list.count < maxPending else { return false }
    list.append(clean)
    guard let data = try? JSONSerialization.data(withJSONObject: list),
          let json = String(data: data, encoding: .utf8) else { return false }
    defaults.set(json, forKey: key)
    return true
  }
}

/// إجراء في تطبيق «الاختصارات»: أتمتة «رسالة من البنك تحتوي على شراء» ← هذا الإجراء.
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
    BankInboxStore.append(message)
    return .result()
  }
}
