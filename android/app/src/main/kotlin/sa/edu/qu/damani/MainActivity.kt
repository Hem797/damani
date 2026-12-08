package sa.edu.qu.damani

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

// FragmentActivity مطلوبة لقفل البصمة (local_auth)
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // صورة التطبيق في قائمة التطبيقات المفتوحة ما تبيّن الفواتير (أندرويد 13+).
        // تصوير الشاشة يبقى مسموح عشان المستخدم يقدر يشارك فاتورته.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) setRecentsScreenshotEnabled(false)
    }
}
