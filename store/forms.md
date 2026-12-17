# إجابات نماذج المتجرين — ضماني

إجابات جاهزة لنماذج الخصوصية والتصنيف. مبنية على اللي يسويه التطبيق فعليًا (راجع `PRIVACY.md`).

---

## Google Play — أمان البيانات (Data safety)

**هل التطبيق يجمع أو يشارك بيانات المستخدم؟** نعم (فقط إذا أنشأ المستخدم حساب).
**هل كل البيانات مشفّرة أثناء النقل؟** نعم.
**هل يقدر المستخدم يطلب حذف بياناته؟** نعم — من داخل التطبيق: حسابي ← حذف الحساب.
**رابط حذف الحساب (مطلوب):** https://github.com/Hem797/damani/blob/main/PRIVACY.md#طلب-حذف-الحساب (قوقل تبي رابط يطلب منه المستخدم الحذف حتى لو مسح التطبيق، ولازم إيميل الدعم يكون مكتوب)

| نوع البيانات | يُجمع؟ | يُشارك؟ | اختياري؟ | الغرض |
|:---|:---|:---|:---|:---|
| المعلومات الشخصية ← **الاسم** | نعم | لا | نعم (الحساب اختياري) | وظائف التطبيق، إدارة الحساب |
| المعلومات الشخصية ← **عنوان البريد الإلكتروني** | نعم | لا | نعم | إدارة الحساب |
| المعلومات الشخصية ← **معرّفات المستخدم** (رقم الحساب في Firebase) | نعم | لا | نعم | إدارة الحساب |
| المعلومات المالية ← **سجل المشتريات** (الفواتير) | نعم | لا | نعم | وظائف التطبيق |
| المعلومات الشخصية ← **معلومات أخرى** (نوع الوثيقة وتاريخ انتهائها، بدون رقمها) | نعم | لا | نعم | وظائف التطبيق |
| المعلومات المالية ← **معلومات مالية أخرى** (المصاريف والميزانية) | نعم | لا | نعم | وظائف التطبيق |
| نشاط التطبيق ← **محتوى آخر ينشئه المستخدم** (وصف العطل في طلب الضمان) | نعم | لا | نعم | وظائف التطبيق |
| الصور والفيديو ← **الصور** | لا — تبقى على الجوال ولا تُرسل | لا | — | — |
| الرسائل ← **SMS** | لا — تنقرا على الجوال بس (لو المستخدم شغّل التسجيل التلقائي)، ونصها ما يطلع منه ولا ينحفظ. المبلغ والمحل يدخلون تحت «معلومات مالية أخرى» | لا | — | — |
| الموقع، جهات الاتصال، الصحة، معرّفات الجهاز | لا | لا | — | — |

> ملاحظة: البيانات اللي تبقى على الجوال فقط ما تُعتبر «مجموعة» حسب تعريف Google.
> لما تشتغل نسخة الصور (S3)، الصور تصير «نعم» هنا وفي App Store: الخطوة 9 في `aws/README.md`.

**الأذونات وسبب كل واحد (Permissions declaration):**
- `CAMERA` — مسح رمز QR وتصوير الفاتورة.
- `POST_NOTIFICATIONS` — تذكير قبل انتهاء الضمان والوثائق، وتنبيه الميزانية.
- `RECEIVE_BOOT_COMPLETED` — إعادة جدولة التذكيرات بعد إعادة تشغيل الجوال.
- `USE_BIOMETRIC` — قفل التطبيق بالبصمة.
- `RECEIVE_SMS` — التسجيل التلقائي لمشتريات البنك (تحت).

### نموذج إذن الرسائل (SMS) — لازم قبل النشر
قوقل تراجع هذا الإذن يدويًا، ويمكن ترفضه. الاستثناء اللي نطلبه: **SMS-based money management** (تطبيقات تتابع الميزانية والمصاريف).

1. Play Console ← App content ← Sensitive app permissions ← SMS and Call Log.
2. اختر الاستثناء فوق، والصق هذا:
```
Damani tracks the user's daily expenses. Saudi banks report each card purchase by SMS, so the core expense-tracking feature reads new incoming SMS messages to log the amount, store, date and category.
The feature is off by default. The user turns it on from Expenses > Automatic logging, sees a full in-app disclosure, and must tap Agree before the runtime permission is requested. Only RECEIVE_SMS is used; READ_SMS is not requested, so older messages are never accessible.
Messages are processed on the device. Message text, card numbers and balances are never stored or transmitted. One-time codes, transfers, ads and personal messages are skipped.
Without the permission, the user can still paste or share a message, or add an expense manually.
```
3. صوّر فيديو قصير: المصاريف ← التسجيل التلقائي ← تشغيل ← الشرح ← موافق ← السماح ← رسالة شراء تنسجل.
4. اذكر الميزة في وصف التطبيق (موجودة في `listing.md`).

**لو رفضت قوقل:** ابنِ نسخة بدون الإذن، وكل شي ثاني يشتغل (اللصق والمشاركة):
```bash
DAMANI_NO_SMS=1 flutter build appbundle --release
```
وشيل سطر التسجيل التلقائي من وصف المتجر ومن السياسة.

### الميزات المالية (Financial features declaration)
لازم ينعبّى لكل تطبيق. ضماني ما يقدّم قروض ولا تحويل ولا استثمار: اختر **My app doesn't provide any financial features**. ولو ظهر خيار لمتابعة المصاريف والميزانية، اختره.

**الإعلانات:** لا يحتوي على إعلانات.
**الجمهور المستهدف:** 18 سنة فما فوق (أو 13+). غير موجّه للأطفال.
**تطبيق حكومي / أخبار / صحة / قروض مالية:** لا.

## Google Play — تصنيف المحتوى (Content rating / IARC)

الفئة: **أداة / إنتاجية (Utility, Productivity, Communication, or Other)**
كل الأسئلة: **لا** (عنف، محتوى جنسي، لغة نابية، مخدرات، قمار، محتوى ينشئه المستخدمون ويُشارك، مشاركة الموقع، مشتريات رقمية).
النتيجة المتوقعة: **الجميع / 3+**.

---

## App Store — خصوصية التطبيق (App Privacy)

**هل تجمع بيانات؟** نعم.

| الفئة ← النوع | مرتبطة بهوية المستخدم؟ | للتتبّع؟ | الغرض |
|:---|:---|:---|:---|
| Contact Info ← **Name** | نعم | لا | App Functionality |
| Contact Info ← **Email Address** | نعم | لا | App Functionality |
| Identifiers ← **User ID** | نعم | لا | App Functionality |
| Purchases ← **Purchase History** | نعم | لا | App Functionality |
| Financial Info ← **Other Financial Info** (المصاريف والميزانية) | نعم | لا | App Functionality |
| User Content ← **Other User Content** (وصف العطل، ومواعيد الوثائق) | نعم | لا | App Functionality |

لازم تطابق `ios/Runner/PrivacyInfo.xcprivacy` (فيه اختبار يتأكد).
باقي الفئات (الموقع، الصحة، الصور، بيانات الاستخدام، التشخيص...): **لا تُجمع**.
**Tracking:** لا — ما يحتاج نافذة App Tracking Transparency.

## App Store — التصنيف العمري (Age Rating)

كل الأسئلة: **None / No** ← النتيجة **4+**.

## App Store — التشفير (Export Compliance)

التطبيق يستخدم التشفير القياسي فقط (HTTPS)، ومحدد في `Info.plist`:
`ITSAppUsesNonExemptEncryption = NO` — فما يطلب منك وثائق تصدير.

## App Store — تسجيل الدخول

- التطبيق يسمح بإنشاء حساب ← **فيه حذف حساب داخل التطبيق** (شرط أبل 5.1.1(v)). ✓
- الدخول بالإيميل فقط (بدون Google/Facebook) ← ما يلزم «Sign in with Apple».
  إذا أضفنا الدخول بـ Google لاحقًا، لازم نضيف Sign in with Apple معه.
