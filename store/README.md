# تجهيز النشر في Google Play وApp Store

كل اللي يحتاجه النشر جاهز هنا. الباقي حسابات المطوّر (باسمك وفيها دفع)، وبعدها نسخ ولصق.

| الملف | وش فيه |
|:---|:---|
| [`listing.md`](listing.md) | اسم التطبيق والوصف والكلمات المفتاحية لكل متجر + ملاحظات المراجعين |
| [`forms.md`](forms.md) | إجابات «أمان البيانات» و«خصوصية التطبيق» والتصنيف العمري والتشفير |
| [`../PRIVACY.md`](../PRIVACY.md) | سياسة الخصوصية (عربي + إنجليزي) — رابطها يُحط في المتجرين |
| [`graphics/ios/`](graphics/ios) | 7 صور شاشات للآيفون 1320×2868 (مقاس 6.9 إنش المطلوب) |
| [`graphics/android/`](graphics/android) | 7 صور شاشات لأندرويد 1080×1920 |
| [`graphics/feature-graphic.png`](graphics/feature-graphic.png) | صورة الغلاف في Google Play 1024×500 |
| [`graphics/icon-512.png`](graphics/icon-512.png) | أيقونة Google Play 512×512 |

ملف الرفع نفسه يطلع تلقائيًا من GitHub في صفحة Releases:
- `Damani-play-store.aab` ← Google Play
- نسخة App Store تُرفع من Xcode (تحت)

---

## قبل أي شي (مرة وحدة)

1. **إيميل التواصل:** اكتبه في `lib/data/device.dart` (`supportEmail`) وفي `listing.md`.
2. **Firebase** (اختياري لكن مستحسن): الخطوات في README الرئيسي. بعدها أنشئ حساب تجريبي واكتبه في «ملاحظات المراجعين».
3. **مفتاح توقيع أندرويد:** عندك ملف `damani-upload.jks` وكلمة المرور.
   ⚠️ احفظهم في مكان آمن (مثل مدير كلمات المرور). لا ترفعهم على GitHub ولا ترسلهم لأحد.
   عشان GitHub يوقّع نسخة المتجر تلقائيًا: المستودع ← **Settings ← Secrets and variables ← Actions ← New repository secret**:
   - `ANDROID_KEYSTORE_BASE64` ← ناتج هذا الأمر على الماك:
     ```bash
     base64 -i damani-upload.jks | pbcopy
     ```
     (ينسخ النص، والصقه في الخانة)
   - `ANDROID_KEYSTORE_PASSWORD` ← كلمة المرور

---

## Google Play

1. سجّل في https://play.google.com/console ← حساب شخصي ← ادفع 25 دولار ← وثّق هويتك.
2. **Create app** ← الاسم «ضماني - فواتيرك وضماناتك» ← اللغة العربية ← App ← Free.
3. من **Dashboard ← Set up your app** عبّي:
   - Privacy policy ← رابط `PRIVACY.md`
   - App access ← «All functionality is available without special access» (أو أعطهم الحساب التجريبي)
   - Ads ← No
   - Content rating ← الإجابات في `forms.md`
   - Target audience ← 18+
   - Data safety ← الإجابات في `forms.md`
   - Government / Financial / Health ← No
4. **Store listing:** انسخ من `listing.md`، وارفع الأيقونة وصورة الغلاف وصور `graphics/android/`.
5. **Testing ← Closed testing:** أنشئ مسار، ارفع `Damani-play-store.aab`، وأضف إيميلات 12 شخص على الأقل.
   ⏳ شرط الحسابات الشخصية الجديدة: 12 مختبر مشتركين لمدة 14 يوم متواصلة قبل ما يفتح لك النشر العام.
6. بعد الـ 14 يوم: **Production ← Create new release** ← ارفع نفس الملف ← **Send for review**.

> Google Play يدير مفتاح التوقيع النهائي (Play App Signing). مفتاحك هو «مفتاح الرفع» — لو ضاع تقدر تطلب تغييره من Play Console.

## App Store

1. سجّل في https://developer.apple.com/programs ← ادفع 99 دولار/سنة.
2. في https://developer.apple.com/account/resources/identifiers سجّل Bundle ID: `sa.edu.qu.damani`.
3. في https://appstoreconnect.apple.com ← **Apps ← +** ← New App ← الاسم والـ Bundle ID ← اللغة العربية.
4. على الماك (مرة وحدة): ثبّت **Xcode** من App Store، و**Flutter**، وبعدها:
   ```bash
   git clone https://github.com/Hem797/damani && cd damani && flutter pub get
   ```
   ```bash
   open ios/Runner.xcworkspace
   ```
   في Xcode: **Runner ← Signing & Capabilities ← Team** ← اختر حسابك.
5. ابنِ وارفع:
   ```bash
   flutter build ipa --release
   ```
   افتح الملف الناتج في `build/ios/ipa/` ببرنامج **Transporter** (من App Store) واضغط **Deliver**.
6. في App Store Connect: انسخ النصوص من `listing.md`، وارفع صور `graphics/ios/`، وعبّي «App Privacy» من `forms.md`، واختر النسخة اللي رفعتها ← **Submit for Review**.
7. تقدر قبل المراجعة تجرّبه أنت وعلي من **TestFlight** (يوصلكم رابط تثبيت عادي).

---

## قائمة مراجعة سريعة

- [x] اسم الحزمة ثابت: `sa.edu.qu.damani`
- [x] نسخة أندرويد موقّعة بمفتاح خاص (AAB)
- [x] targetSdk 36 (يوافق شرط Google Play الحالي)
- [x] أيقونات بكل المقاسات بدون شفافية (شرط أبل)
- [x] سبب كل إذن مكتوب بالعربي (الكاميرا، الصور، Face ID)
- [x] `ITSAppUsesNonExemptEncryption = NO`
- [x] حذف الحساب من داخل التطبيق (شرط أبل وGoogle)
- [x] سياسة خصوصية على رابط عام
- [x] التطبيق يشتغل بدون حساب (المراجعين يقدرون يجربونه)
- [ ] إيميل التواصل
- [ ] ربط Firebase + حساب تجريبي للمراجعين
- [ ] حسابات المطوّر
