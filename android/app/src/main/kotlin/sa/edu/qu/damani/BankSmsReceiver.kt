package sa.edu.qu.damani

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

/// يقرر هل الرسالة شراء من بنك، قبل ما ينحفظ منها أي شي.
/// نفس كلمات lib/data/bank_sms.dart بالحرف (test/native_security_test.dart يتأكد إنهم متطابقين).
object BankSmsFilter {
    private val options = setOf(RegexOption.IGNORE_CASE)
    private val ignore = Regex("""رمز\s*(?:التحقق|التفعيل|الدخول|سري)|كلمة\s*(?:المرور|السر)|\bOTP\b|verification|one[- ]time|حوال|تحويل|transfer|إيداع|ايداع|deposit|راتب|salary|استرداد|مسترد|refund|reversal|عكس\s*عملية|مرفوض|رفض|declined|غير\s*كاف|insufficient|سحب\s*نقدي|cash\s*withdrawal|\bATM\b|صراف""", options)
    private val purchase = Regex("""شراء|مشتريات|purchase|\bPOS\b|نقاط\s*البيع|apple\s*pay|أبل\s*باي|ابل\s*باي|مدى\s*باي|mada\s*pay|سداد|مدفوعات|دفع|payment|paid|خصم\s*مبلغ|debited""", options)
    private val hidden = Regex("[\\p{Cc}\\p{Cf}\\u00A0]")
    private val digit = Regex("[0-9\u0660-\u0669\u06F0-\u06F9]")

    /// أسماء البنوك والمحافظ في السعودية والخليج مثل ما تطلع في الرسائل.
    private val bankSender = Regex("""bank|rajhi|alahli|\bSNB|alinma|\bSAB|fransi|\bBSF|\bANB|albilad|jazira|\bSAIB|\bGIB|meem|stc\s*pay|\bD360|urpay|barq|mobily\s*pay|tiqmo|\bNBD|\bNBK|\bQNB|\bFAB\b|بنك|مصرف|الراجحي|الأهلي|الإنماء|البلاد|الجزيرة""", options)
    /// علامة إنها عملية بطاقة أو حساب، مو إعلان.
    private val card = Regex("""بطاق|\bcard\b|مدى|\bmada\b|فيزا|\bvisa\b|mastercard|ماستركارد|حساب|\baccount\b|\ba/c\b|رصيد|balance|apple\s*pay|أبل\s*باي|ابل\s*باي|نقاط\s*البيع|\bPOS\b""", options)
    private val promo = Regex("""%|٪|https?:|www\.|\bكود|عرض|عروض|وف[ّ]?ر|احصل|اشترك|\boffer|\bsave\b|\bcode\b""", options)

    /// البنوك ترسل باسم (AlRajhiBank)، مو برقم جوال: رسالة من شخص عادي تنترك مثل ما هي.
    /// والإعلانات في السعودية اسم مرسلها ينتهي بـ «-AD» (شرط هيئة الاتصالات)، فتنترك بعد.
    fun isNamedSender(sender: String?): Boolean =
        sender != null && sender.any { it.isLetter() } && !sender.trim().endsWith("-AD", ignoreCase = true)

    /// على الآيفون المستخدم يحدد اسم بنكه. هنا توصلنا رسائل كل الشركات، فمرسل ما نعرفه لازم تكون رسالته عملية بطاقة واضحة.
    fun accepts(sender: String?, body: String): Boolean {
        if (sender == null || !isNamedSender(sender) || body.length > BankInbox.MAX_LENGTH * 4) return false
        val text = body.replace(hidden, " ")
        if (ignore.containsMatchIn(text) || !purchase.containsMatchIn(text) || !digit.containsMatchIn(text)) return false
        return bankSender.containsMatchIn(sender) || (card.containsMatchIn(text) && !promo.containsMatchIn(text))
    }
}

/// التسجيل التلقائي على أندرويد: رسالة SMS جديدة وصلت.
/// - النظام بس يقدر يناديه (BROADCAST_SMS في الـ manifest)، فما يقدر تطبيق ثاني يرسل له رسالة مزوّرة.
/// - ما يشتغل إلا لو المستخدم شغّله من داخل ضماني.
/// - الرسائل القديمة ما تنقرا أبد (ما نطلب READ_SMS)، وغير رسائل الشراء تنترك بدون ما ينحفظ منها شي.
class BankSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION || !BankInbox.autoOn(context)) return
        val parts = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (e: Exception) {
            null
        }
        if (parts.isNullOrEmpty()) return
        // الرسالة الطويلة توصل مقسّمة: نجمعها
        val body = parts.joinToString("") { it?.displayMessageBody.orEmpty() }
        if (!BankSmsFilter.accepts(parts.first()?.displayOriginatingAddress, body)) return
        if (BankInbox.append(context, body)) MainActivity.bankMessageArrived()
    }
}
