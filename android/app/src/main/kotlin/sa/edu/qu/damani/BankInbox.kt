package sa.edu.qu.damani

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/// صندوق رسائل البنك المؤقت (نفس مكان shared_preferences). المشاركة والتسجيل التلقائي يكتبون فيه،
/// وضماني يقراه ويتحقق منه ويمسحه أول ما يفتح (lib/data/bank_sms.dart → BankInbox). ولا شي يطلع للنت من هنا.
object BankInbox {
    private const val PREFS = "FlutterSharedPreferences"
    private const val KEY = "flutter.damani.pendingSms"
    private const val AUTO_KEY = "flutter.damani.autoSms"
    private const val MAX_PENDING = 50
    const val MAX_LENGTH = 1000

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /// المستخدم وافق داخل ضماني وشغّل التسجيل التلقائي؟ (إذن النظام لحاله ما يكفي)
    fun autoOn(context: Context): Boolean = try {
        prefs(context).getBoolean(AUTO_KEY, false)
    } catch (e: ClassCastException) {
        false
    }

    @Synchronized
    fun append(context: Context, raw: String?): Boolean {
        val text = raw?.trim()?.take(MAX_LENGTH)
        if (text.isNullOrEmpty()) return false
        val prefs = prefs(context)
        val list = try {
            JSONArray(prefs.getString(KEY, "[]"))
        } catch (e: Exception) {
            JSONArray()
        }
        if (list.length() >= MAX_PENDING) return false
        list.put(JSONObject().put("t", text).put("at", System.currentTimeMillis())) // الوقت: لو الرسالة ما فيها تاريخ
        return prefs.edit().putString(KEY, list.toString()).commit()
    }
}
