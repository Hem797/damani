# ضماني — Damani

تطبيق أندرويد (Flutter) لحفظ **فواتير المشتريات وضماناتها**، والتذكير قبل انتهاء الضمان، وعرض **إحصائيات المصروفات** — مشروع مقرر تطوير تطبيقات الأندرويد، جامعة القصيم — الكلية التطبيقية بعنيزة.

**الفريق:** إبراهيم نعيم العبودي · علي إبراهيم العدل
**إشراف:** د. عبدالعزيز البقمي

> لا فاتورة تضيع، ولا ضمان يفوتك.

<p align="center">
  <img src="docs/screenshots/home.png" width="200">
  <img src="docs/screenshots/scan.png" width="200">
  <img src="docs/screenshots/details.png" width="200">
  <img src="docs/screenshots/stats.png" width="200">
</p>

## تنزيل التطبيق على الجوال

كل ما ينرفع تعديل على `main`، GitHub يبني التطبيق تلقائيًا للجوالين وينزّله في صفحة **Releases**:
https://github.com/Hem797/damani/releases/latest

### أندرويد
1. افتح الرابط من الجوال ونزّل **Damani-android.apk**.
2. اضغط على الملف ← إذا طلب «السماح من هذا المصدر» فعّله ← **تثبيت**.

### آيفون
أبل ما تسمح بتثبيت ملف مباشرة مثل أندرويد، فنثبّته من الكمبيوتر (ماك أو ويندوز) بحساب Apple ID العادي المجاني:
1. نزّل **Damani-iphone.ipa** على الكمبيوتر.
2. نزّل برنامج **Sideloadly** من https://sideloadly.io وثبّته.
3. وصّل الآيفون بالكيبل، واسحب ملف IPA داخل Sideloadly، واكتب إيميل Apple ID، واضغط **Start**.
4. في الآيفون: الإعدادات ← عام ← VPN وإدارة الجهاز ← اختر حسابك ← **وثوق**.
5. أول مرة: الإعدادات ← الخصوصية والأمان ← **وضع المطوّر** ← تشغيل (الجوال يعيد التشغيل).

> بالحساب المجاني التطبيق يشتغل 7 أيام، وبعدها تعيد الخطوة 3. للتوزيع الدائم برابط TestFlight أو App Store يلزم حساب Apple Developer (99 دولار بالسنة).

## تشغيل المشروع للتطوير

1. ثبّت Flutter (الإصدار 3.27 أو أحدث): https://docs.flutter.dev/get-started/install
2. انسخ المستودع وثبّت الحزم:

```bash
git clone https://github.com/Hem797/damani
cd damani
flutter pub get
```

3. وصّل الجوال (أو شغّل المحاكي) واضغط **F5** في VS Code، أو:

```bash
flutter run
```

> التشغيل على الآيفون مباشرة من VS Code يحتاج جهاز ماك وعليه Xcode.

## الشاشات (مطابقة لتصميم Figma)

| الشاشة | الملف |
|:---|:---|
| البداية + التعريف (3 صفحات) | `lib/screens/splash_onboarding.dart` |
| تسجيل الدخول + رمز التحقق | `lib/screens/auth_screens.dart` |
| الرئيسية، فواتيري، الإحصائيات، حسابي + شريط التنقل وقائمة الإضافة | `lib/screens/main_shell.dart` |
| مسح QR، بيانات الفاتورة، تم الحفظ، طلب الضمان، متابعة الطلب، الإشعارات | `lib/screens/flow_screens.dart` |
| تفاصيل المنتج والضمان | `lib/screens/product_screens.dart` |

## هيكل الكود

```
lib/
├── main.dart              ← نقطة البداية + المسارات (Routes)
├── theme/app_theme.dart   ← الألوان والخطوط والظلال (نفس Styles في Figma)
├── data/models.dart       ← نماذج البيانات (الفاتورة، طلب الضمان، الإشعار) + التواريخ بالعربي
├── data/store.dart        ← مخزن البيانات والحفظ والإحصائيات والإشعارات
├── data/device.dart       ← الكاميرا والمعرض وواتساب والبريد والنسخ
├── data/demo_data.dart    ← البيانات التجريبية + قراءة رمز QR الضريبي (ZATCA TLV)
├── widgets/ui.dart        ← المكونات المشتركة: الأزرار، البطاقات، الشارات، الرسوم البيانية
└── screens/               ← الشاشات
```

- البيانات محفوظة على الجهاز (`shared_preferences`) في `lib/data/store.dart`، وكل الشاشات تتحدث تلقائيًا عند الإضافة أو الحذف.
- أول تشغيل يضيف بيانات تجريبية تواريخها محسوبة من تاريخ اليوم (تقدر ترجعها أو تحذفها من «حسابي»).
- الواجهة عربية بالكامل واتجاهها من اليمين لليسار (RTL).
- الخط: IBM Plex Sans Arabic (موجود داخل `assets/fonts`).
- الأيقونات: Material Icons المدمجة في Flutter.

## طريقة العمل كفريق من VS Code (بدون أوامر)

**أول مرة فقط:** في VS Code اضغط `Ctrl/Cmd + Shift + P` ← اكتب **Git: Clone** ← الصق `https://github.com/Hem797/damani` ← اختر مكان الحفظ ← **Open**. وثبّت الإضافات اللي يقترحها VS Code (Flutter و Dart).

**كل يوم:**
1. افتح المشروع — VS Code يجيب تعديلات زميلك تلقائيًا، اضغط **Sync Changes** 🔄 لو ظهر.
2. عدّل على الكود.
3. من أيقونة **Source Control** (يسار الشاشة): اكتب وصف التعديل واضغط **Commit** ✓ — يرفع التعديل مباشرة.

> نصيحة: لا تعدّلون على نفس الملف بنفس الوقت؛ قسّموا الشغل بالشاشات (كل واحد ملفاته).
> للتشغيل: اضغط **F5**.

## وش يشتغل في التطبيق

- [x] مسح QR حقيقي بالكاميرا (`mobile_scanner`) يقرأ رمز هيئة الزكاة والضريبة ويعبّي الفاتورة تلقائيًا
- [x] تصوير الفاتورة أو رفعها من المعرض (`image_picker`) وإرفاق بطاقة الضمان
- [x] إدخال يدوي مع التحقق من الحقول، وحساب تاريخ انتهاء الضمان
- [x] حفظ الفواتير على الجوال، والبحث والفلترة والترتيب
- [x] الإحصائيات محسوبة من فواتيرك: حسب الشهر والسنة والفئة والمتجر والضريبة
- [x] إشعارات داخل التطبيق: الضمانات القريبة، مهلة الاسترجاع، الفواتير الجديدة، طلبات الصيانة
- [x] طلب صيانة يُرسل للمتجر عبر واتساب أو البريد (`url_launcher`) ومتابعة حالته
- [x] تنبيهات النظام قبل انتهاء الضمان (30 و7 أيام ويوم) وآخر يوم للاسترجاع (`flutter_local_notifications`) — تشتغل حتى لو التطبيق مقفل
- [x] قفل التطبيق بالبصمة أو قفل الجوال (`local_auth`)
- [x] الوضع الليلي (حسب الجوال / فاتح / داكن)
- [x] نسخة احتياطية في ملف واحد مع الصور، واسترجاعها (`share_plus`, `file_picker`)
- [x] حساب حقيقي بالإيميل وكلمة المرور، واستعادة كلمة المرور، وحذف الحساب (`firebase_auth`)
- [x] حفظ سحابي ومزامنة الفواتير بين الأجهزة (`cloud_firestore`) — كل مستخدم يشوف بياناته بس (`firestore.rules`)
- [x] صفحة الشروط وسياسة الخصوصية داخل التطبيق
- [x] اختبارات للمنطق والمزامنة والنسخ الاحتياطي والأمان: `flutter test` + `tests/rules`

## ربط Firebase (الحساب والحفظ السحابي) — مرة وحدة

بدون هذي الخطوات التطبيق يشتغل كامل لكن على الجوال فقط (بدون حساب). كل شي مجاني (باقة Spark).

1. ادخل https://console.firebase.google.com ← **Create a project** ← سمّه `damani` (تقدر تطفي Google Analytics).
2. **Build ← Authentication ← Get started ← Email/Password ← Enable ← Save**.
3. **Build ← Firestore Database ← Create database** ← اختر أقرب موقع ← **Start in production mode**.
   بعدها افتح تبويب **Rules** وامسح اللي فيه والصق محتوى ملف `firestore.rules` من المشروع ← **Publish**.
4. من ⚙️ **Project settings ← Your apps**:
   - اضغط أيقونة أندرويد ← Package name: `sa.edu.qu.damani` ← **Register app** ← نزّل ملف `google-services.json`.
   - اضغط أيقونة أبل ← Bundle ID: `sa.edu.qu.damani` ← **Register app** ← نزّل ملف `GoogleService-Info.plist`.
5. انسخ القيم من الملفين إلى `lib/data/firebase_config.dart`:

| في الملف | من `google-services.json` | من `GoogleService-Info.plist` |
|:---|:---|:---|
| `projectId` | `project_id` | `PROJECT_ID` |
| `messagingSenderId` | `project_number` | `GCM_SENDER_ID` |
| `storageBucket` | `storage_bucket` | `STORAGE_BUCKET` |
| `androidApiKey` / `iosApiKey` | `current_key` | `API_KEY` |
| `androidAppId` / `iosAppId` | `mobilesdk_app_id` | `GOOGLE_APP_ID` |

> هذي القيم مو سرية (موجودة داخل أي تطبيق يستخدم Firebase). الحماية الفعلية هي قواعد `firestore.rules`.

ارفع التعديل، وGitHub يبني نسخة جديدة فيها تسجيل الدخول والحفظ السحابي.

## الأمان والخصوصية

- قاعدة البيانات: كل مستخدم يقرأ ويكتب `users/{uid}` حقه بس، وأي شي ثاني مرفوض (`firestore.rules`).
- كلمة المرور 8 أحرف على الأقل وفيها حروف وأرقام، وFirebase يحفظها مشفّرة (ما نشوفها أبدًا).
- تسجيل الخروج يمسح الفواتير من الجوال (تبقى في الحساب)، وحذف الحساب يمسح كل بياناته من السحابة.
- البصمة تتم عن طريق نظام الجوال، وما يوصل التطبيق أي شي منها.
- الصور تبقى على الجوال وما ترتفع للسحابة.
- قواعد Firestore تقبل نفس شكل الفاتورة وطلب الضمان بالضبط (الحقول وأنواعها وأطوالها)، ومختبرة على المحاكي في `tests/rules`.
- النصوص تتنظّف من الرموز المخفية ولها حد للطول (`lib/data/text_clean.dart`)، واسترجاع النسخة الاحتياطية ما يقبل مسارات ملفات من برا الملف.
- أندرويد: النسخ الاحتياطي التلقائي مطفي (`allowBackup=false`)، وبدون HTTP. iOS: ATS على الافتراضي.
- السجلات تكتب نوع الخطأ بس، بدون إيميلات أو بيانات.
- المكتبات مثبّتة بنسخ محددة، وأي مكتبة جديدة لازم عمرها أسبوعين على الأقل.
- التقرير الكامل (القواعد العشرين): [`docs/security-audit-2026-12-05.md`](docs/security-audit-2026-12-05.md).

### الاختبارات قبل أي رفع

```bash
flutter analyze && flutter test
```

`flutter test` يشمل: فحص الأسرار (`test/secrets_scan_test.dart`)، وتثبيت المكتبات (`test/dependencies_test.dart`)، وإعدادات الأمان في أندرويد وiOS (`test/native_security_test.dart`)، وتنظيف المدخلات (`test/input_safety_test.dart`).

فحص تاريخ git كامل من الأسرار:

```bash
SCAN_HISTORY=1 flutter test test/secrets_scan_test.dart
```

اختبارات قواعد Firestore (تحتاج Java و `firebase-tools`):

```bash
npm --prefix tests/rules ci && npm --prefix tests/rules test
```

## المراحل القادمة

- [ ] الدخول بحساب Google وApple
- [ ] رفع صور الفواتير للسحابة (يحتاج Firebase Storage — باقة مدفوعة)
- [ ] المشاركة العائلية
