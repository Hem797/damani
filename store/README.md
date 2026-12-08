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
2. **Firebase ✅ مربوط** (`damani-qu`). الباقي عليك: من التطبيق نفسه سوّ **حساب تجريبي للمراجعين** (إيميل وكلمة مرور جديدة)،
   واكتبه في خانة ملاحظات المراجعين داخل Play Console وApp Store Connect بس — **مو في أي ملف بالمستودع** (المستودع عام).
   - بعد أول رفع على Google Play: من **Play Console ← Setup ← App signing** انسخ **SHA-256 لمفتاح Google** وأضفه في
     Firebase ← Project settings ← تطبيق أندرويد ← Add fingerprint (عشان النسخة اللي يوقّعها Google تتعرّف عليها خدمات Google).
3. **مفتاح توقيع أندرويد (جاهز على الماك):**
   - الملف: `~/damani-signing/damani-upload.jks` (برا مجلد المشروع، صلاحيته لصاحب الجهاز بس) — الـ alias: `upload`.
   - `android/key.properties` يأشّر عليه (متجاهل في git، وفحص الأسرار يمنع رفعه).
   - بصمة الملف (SHA-256 للملف نفسه): `15be35584e99badafb95c17c62d899864457420e6444c7e9a6a4020a2e435293`
   - بصمة الشهادة (اللي تطلبها Google Play وFirebase): `EC:38:CE:C7:54:E1:7E:C4:6A:7F:0F:C2:D7:02:AB:42:4B:20:6B:72:D4:1E:2A:98:16:DF:F5:01:E5:69:73:4F`
   - ⚠️ احفظ نسخة من الملف وكلمة المرور في مدير كلمات المرور. لا ترفعهم على GitHub ولا ترسلهم لأحد.

   عشان GitHub يوقّع نسخة المتجر تلقائيًا، أضف السرّين (مرة وحدة) من الماك:
   ```bash
   base64 -i ~/damani-signing/damani-upload.jks | gh secret set ANDROID_KEYSTORE_BASE64 --repo Hem797/damani
   ```
   ```bash
   gh secret set ANDROID_KEYSTORE_PASSWORD --repo Hem797/damani
   ```
   (الثاني يطلب منك تلصق كلمة المرور.) أو من الموقع: **Settings ← Secrets and variables ← Actions ← New repository secret**.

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
4. على الماك (مرة وحدة) — المشروع منسوخ في `~/Desktop/damani` والحزم مثبّتة:
   - **Xcode ← Settings ← Accounts ← +** ← سجّل بحساب Apple Developer (المدفوع).
     الموجود الحين على الماك شهادة تطوير لفريق شخصي مجاني (`9F83P7R5B8`)، وهذا ما يرفع على App Store.
   - افتح المشروع:
     ```bash
     open ~/Desktop/damani/ios/Runner.xcworkspace
     ```
   - **Runner ← Signing & Capabilities ← Team** ← اختر فريقك المدفوع، وخلّ **Automatically manage signing** شغّال.
     Xcode يسوي شهادة التوزيع وملف التوقيع بنفسه. احفظ وسوّ commit لتغيير `project.pbxproj` (فيه رقم الفريق بس، مو سر).
5. ابنِ وارفع:
   ```bash
   cd ~/Desktop/damani && flutter build ipa --release --build-number=2
   ```
   (زِد `--build-number` كل رفعة.) افتح الملف الناتج في `build/ios/ipa/` ببرنامج **Transporter** (من App Store) واضغط **Deliver**،
   أو افتح `build/ios/archive/Runner.xcarchive` في Xcode ← **Distribute App ← App Store Connect**.
6. في App Store Connect: انسخ النصوص من `listing.md`، وارفع صور `graphics/ios/`، وعبّي «App Privacy» من `forms.md`، واختر النسخة اللي رفعتها ← **Submit for Review**.
7. تقدر قبل المراجعة تجرّبه أنت وعلي من **TestFlight** (يوصلكم رابط تثبيت عادي).

---

## قائمة مراجعة سريعة

- [x] اسم الحزمة ثابت: `sa.edu.qu.damani`
- [x] نسخة أندرويد موقّعة بمفتاح خاص (AAB) — المفتاح على الماك ومتأكد من بصمته
- [x] المسح الأمني النهائي (القواعد العشرين): [`docs/security-audit-2026-12-08.md`](../docs/security-audit-2026-12-08.md)
- [x] قواعد Firestore مشددة ومختبرة (`tests/rules`)
- [x] النسخ الاحتياطي التلقائي في أندرويد مطفي
- [x] targetSdk 36 (يوافق شرط Google Play الحالي)
- [x] أيقونات بكل المقاسات بدون شفافية (شرط أبل)
- [x] سبب كل إذن مكتوب بالعربي (الكاميرا، الصور، Face ID)
- [x] `ITSAppUsesNonExemptEncryption = NO`
- [x] حذف الحساب من داخل التطبيق (شرط أبل وGoogle)
- [x] سياسة خصوصية على رابط عام
- [x] التطبيق يشتغل بدون حساب (المراجعين يقدرون يجربونه)
- [ ] إيميل التواصل
- [x] ربط Firebase (`damani-qu`) والقواعد مرفوعة
- [ ] حساب تجريبي للمراجعين (يُكتب في المتجر بس)
- [ ] حسابات المطوّر (وفيها التحقق بخطوتين)
- [ ] تسجيل حساب Apple Developer في Xcode واختيار الـ Team
- [ ] إضافة سرّي التوقيع في GitHub Secrets
- [x] مسح أمني نهائي بأعلى جهد
- [ ] بعد أول رفع: App Check، وبصمة Google Play في Firebase، وتقييد مفاتيح Firebase (التفاصيل في تقرير المسح)
