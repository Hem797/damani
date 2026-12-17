package sa.edu.qu.damani

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

// FragmentActivity مطلوبة لقفل البصمة (local_auth)
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var pending: MethodChannel.Result? = null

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

    /// يضيف النص المشارك لصندوق رسائل البنك المؤقت (BankInbox.kt).
    private fun saveSharedText(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND || intent.type != "text/plain") return
        // فتح التطبيق من قائمة التطبيقات الأخيرة يعيد نفس المشاركة القديمة: ما نسجّل نفس الرسالة مرتين
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)
        intent.action = null
        BankInbox.append(this, text)
    }

    // ───────────── إذن رسائل SMS (lib/data/auto_sms.dart) ─────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "supported" -> result.success(smsDeclared())
                    "granted" -> result.success(smsGranted())
                    "request" -> requestSms(result)
                    "openSettings" -> result.success(openAppSettings())
                    else -> result.notImplemented()
                }
            }
        }
        current = WeakReference(this)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        if (current?.get() === this) current = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /// الإذن موجود في هذي النسخة؟ نسخة بدون إذن الرسائل (android/app/build.gradle.kts → DAMANI_NO_SMS) ترجع للمشاركة.
    private fun smsDeclared(): Boolean {
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)) return false
        val info = packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
        return info.requestedPermissions?.contains(Manifest.permission.RECEIVE_SMS) == true
    }

    private fun smsGranted() = checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED

    private fun requestSms(result: MethodChannel.Result) {
        if (!smsDeclared()) return result.success("unsupported")
        if (smsGranted()) return result.success("granted")
        if (pending != null) return result.success("denied")
        pending = result
        requestPermissions(arrayOf(Manifest.permission.RECEIVE_SMS), SMS_REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != SMS_REQUEST) return
        val answer = when {
            smsGranted() -> "granted"
            // النظام ما عاد يطلّع النافذة (رفض مرتين، أو نسخة من برا Google Play): لازم الإعدادات
            grantResults.isNotEmpty() && !shouldShowRequestPermissionRationale(Manifest.permission.RECEIVE_SMS) -> "blocked"
            else -> "denied"
        }
        pending?.success(answer)
        pending = null
    }

    private fun openAppSettings(): Boolean = try {
        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
        true
    } catch (e: Exception) {
        false
    }

    companion object {
        private const val CHANNEL = "damani/sms"
        private const val SMS_REQUEST = 7301
        private var current: WeakReference<MainActivity>? = null

        /// وصلت رسالة شراء وضماني مفتوح: تنسجل على طول بدل ما تنتظر الفتحة الجاية.
        fun bankMessageArrived() {
            current?.get()?.let { a -> a.runOnUiThread { a.channel?.invokeMethod("arrived", null) } }
        }
    }
}
