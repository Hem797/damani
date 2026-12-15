package sa.edu.qu.damani

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import org.json.JSONArray

// FragmentActivity مطلوبة لقفل البصمة (local_auth)
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // رسالة بنك مشاركة لضماني: نحفظها قبل ما يشتغل Flutter (مرة وحدة بس، مو عند إعادة إنشاء الشاشة)
        if (savedInstanceState == null) saveSharedText(intent)
        super.onCreate(savedInstanceState)
        // صورة التطبيق في قائمة التطبيقات المفتوحة ما تبيّن الفواتير (أندرويد 13+).
        // تصوير الشاشة يبقى مسموح عشان المستخدم يقدر يشارك فاتورته.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) setRecentsScreenshotEnabled(false)
    }

    override fun onNewIntent(intent: Intent) {
        saveSharedText(intent)
        super.onNewIntent(intent)
    }

    /// يضيف النص المشارك لصندوق رسائل البنك المؤقت (نفس مكان shared_preferences).
    /// ضماني يقراه ويتحقق منه ويمسحه أول ما يفتح (lib/data/bank_sms.dart → BankInbox). ولا شي يطلع للنت من هنا.
    private fun saveSharedText(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND || intent.type != "text/plain") return
        // فتح التطبيق من قائمة التطبيقات الأخيرة يعيد نفس المشاركة القديمة: ما نسجّل نفس الرسالة مرتين
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()?.take(MAX_LENGTH)
        intent.action = null
        if (text.isNullOrEmpty()) return
        val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        val list = try {
            JSONArray(prefs.getString(KEY, "[]"))
        } catch (e: Exception) {
            JSONArray()
        }
        if (list.length() >= MAX_PENDING) return
        list.put(text)
        prefs.edit().putString(KEY, list.toString()).commit()
    }

    companion object {
        private const val KEY = "flutter.damani.pendingSms"
        private const val MAX_PENDING = 50
        private const val MAX_LENGTH = 1000
    }
}
