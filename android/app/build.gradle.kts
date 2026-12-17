import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// مفتاح توقيع نسخة المتجر: يُقرأ من android/key.properties (مو مرفوع على GitHub).
// نسخة release بدون المفتاح ترفض البناء — إلا إذا طلبناها صراحة بـ DAMANI_ALLOW_DEBUG_SIGNING=1
// (للـ APK التجريبي في GitHub Releases بس، ومستحيل يرتفع على المتجر لأنه موقّع بمفتاح التطوير).
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "sa.edu.qu.damani"
    // مكتبة التنبيهات و androidx.core تحتاج API 37
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // مطلوب لمكتبة التنبيهات المجدولة
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "sa.edu.qu.damani"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (keyProps.containsKey("storeFile")) {
            create("upload") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keyProps.containsKey("storeFile")) signingConfigs.getByName("upload") else signingConfigs.getByName("debug")
        }
    }
}

// التسجيل التلقائي لرسائل البنك يحتاج إذن RECEIVE_SMS (src/autosms/AndroidManifest.xml).
// لو Google Play رفض الإذن: ابنِ بـ DAMANI_NO_SMS=1، فينشال الإذن كامل ويرجع التطبيق لطريقة المشاركة بدون أي تعديل ثاني.
if (System.getenv("DAMANI_NO_SMS") != "1") {
    androidComponents {
        onVariants { it.sources.manifests.addStaticManifestFile("src/autosms/AndroidManifest.xml") }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

gradle.taskGraph.whenReady {
    val wantsRelease = allTasks.any { it.name.contains("Release") }
    if (wantsRelease && !keyProps.containsKey("storeFile") && System.getenv("DAMANI_ALLOW_DEBUG_SIGNING") != "1") {
        throw GradleException(
            "مفتاح التوقيع ناقص: سوّ android/key.properties (الخطوات في store/README.md)، " +
                "أو للنسخة التجريبية بس: DAMANI_ALLOW_DEBUG_SIGNING=1"
        )
    }
}
