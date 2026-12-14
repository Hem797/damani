# سياسة الخصوصية — تطبيق ضماني

آخر تحديث: 5 ديسمبر 2026

ضماني تطبيق لحفظ فواتير المشتريات وضماناتها والتذكير قبل انتهائها. نحترم خصوصيتك، وهذي السياسة توضّح وش نحفظ وكيف.

## البيانات اللي يتعامل معها التطبيق
- **الفواتير وبيانات الضمان** اللي تضيفها: اسم المنتج، المتجر، السعر، الضريبة، التاريخ، مدة الضمان، الرقم التسلسلي.
- **طلبات الصيانة** اللي تسجّلها داخل التطبيق.
- **اسمك**، و**إيميلك** إذا أنشأت حساب.
- **الصور** (الفاتورة وبطاقة الضمان وصور الأعطال): تنحفظ داخل التطبيق على جوالك، وإذا سجّلت بإيميلك ترتفع نسخة منها لحسابك (شوف «وين تنحفظ»).

## وين تنحفظ
- بدون حساب: كل البيانات على جوالك فقط.
- مع حساب: تنحفظ نسخة من بياناتك في Google Firebase (Authentication وCloud Firestore)، وصورك في Amazon S3 (حاوية خاصة ومشفّرة)، عشان ترجع لو غيّرت جوالك. الاتصال مشفّر (HTTPS)، وقواعد قاعدة البيانات تمنع أي حساب غير حسابك من قراءة بياناتك، والصور ما توصلها إلا بروابط مؤقتة لملفاتك أنت بعد ما نتحقق من دخولك. ولما تحذف فاتورة تنحذف صورها من السحابة.
- كلمة المرور يتعامل معها Firebase Authentication مباشرة وتنحفظ مشفّرة، وما نقدر نشوفها.
- في أندرويد، بيانات التطبيق ما تدخل في النسخ الاحتياطي التلقائي لـ Google ولا تنتقل تلقائيًا للجوال الجديد (حماية لفواتيرك). تنقلها بملف «النسخة الاحتياطية» من داخل التطبيق أو بحسابك.

## الأذونات
- **الكاميرا**: لمسح رمز QR وتصوير الفاتورة، وقت ما تطلب أنت فقط.
- **الصور**: لاختيار صورة فاتورة من المعرض، وقت ما تطلب أنت فقط.
- **Gmail (اختياري)**: صلاحية قراءة فقط (gmail.readonly) وقت ما تضغط «اربط Gmail». ندوّر في إيميلات نون وأمازون وجرير وإكسترا بس، والإيميلات تنقرا وتنحلل على جوالك وما تنحفظ ولا ترتفع لأي خادم. ولا فاتورة تنحفظ إلا بعد ما تراجعها وتضغط «حفظ»، وبعد البحث نلغي الصلاحية. استخدامنا لبيانات Google يلتزم بسياسة Google API Services User Data Policy بما فيها شروط Limited Use.
- **رسائل البنك (اختياري)**: ضماني ما يقدر يقرا رسائلك. أنت اللي ترسل له رسالة الشراء (لصق، أو مشاركة على أندرويد، أو أتمتة «الاختصارات» على iPhone اللي تجهزها بنفسك). الرسالة تنقرا على جوالك وما ينحفظ منها إلا المبلغ واسم المحل والتاريخ والتصنيف — بدون نص الرسالة ولا رقم البطاقة ولا الرصيد. رسائل رموز التحقق والحوالات والإيداعات تتجاهل. ومع حساب، ترتفع المصاريف لحسابك مثل الفواتير.
- **التنبيهات**: لتذكيرك قبل انتهاء الضمان ومهلة الاسترجاع. التنبيهات تُجدول على جوالك.
- **البصمة / Face ID**: لقفل التطبيق. التحقق يتم بالكامل عن طريق نظام الجوال، وما يوصل التطبيق أي بيانات منه.

## المشاركة
ما نبيع بياناتك ولا نشاركها مع أي جهة، وما في التطبيق إعلانات ولا أدوات تتبّع أو تحليلات.
لما ترسل طلب صيانة للمتجر، التطبيق يفتح واتساب أو البريد برسالة جاهزة، وأنت اللي ترسلها.

## حذف البيانات
- «حسابي ← حذف كل الفواتير»: يحذف فواتيرك من جوالك ومن حسابك.
- «حسابي ← حذف الحساب»: يحذف حسابك وكل بياناته وصوره من السحابة نهائيًا.
- حذف التطبيق يحذف كل البيانات المحفوظة على الجوال.

## الأطفال
التطبيق غير موجّه للأطفال دون 13 سنة، وما نجمع بيانات منهم عن قصد.

## التواصل
لأي سؤال عن الخصوصية: من داخل التطبيق «حسابي ← تواصل معنا»، أو عبر صفحة المشروع: https://github.com/Hem797/damani/issues

---

# Privacy Policy — Damani

Last updated: December 5, 2026

Damani helps you keep purchase invoices and warranties and reminds you before they expire.

- **Data handled:** invoices and warranty details you enter, repair requests, your name, and your email if you create an account. Photos (invoices, warranty cards) stay on your device only.
- **Storage:** without an account, everything stays on your device. With an account, a copy of your data is stored in Google Firebase (Authentication, Cloud Firestore) and your photos in Amazon S3 (a private, encrypted bucket), encrypted in transit; security rules allow only your account to read or write your data, and photos are reachable only through short-lived links to your own files after your sign-in is verified. Deleting an invoice also deletes its photos from the cloud; deleting your account deletes all of its data and photos. Passwords are handled by Firebase Authentication and are never visible to us. On Android, app data is excluded from Google's automatic backup and device transfer; move it with the in-app backup file or your account.
- **Permissions:** camera (scan QR / photograph invoices, on request), photos (pick an invoice image, on request), notifications (local warranty reminders), biometrics (app lock, handled entirely by the OS), Gmail (optional, read-only `gmail.readonly`, only when you tap "Connect Gmail"; only emails from Noon, Amazon, Jarir and eXtra are searched, parsed on your device, never stored or uploaded; nothing is saved until you review and confirm each invoice; access is revoked after each search; use of Google user data complies with the Google API Services User Data Policy, including the Limited Use requirements).
- **Bank SMS (optional):** Damani cannot read your messages. You hand it a purchase message yourself (paste, Android share, or an iPhone Shortcuts automation you set up). It is parsed on your device; only the amount, merchant name, date and category are kept — never the message text, card number or balance. OTP, transfer and deposit messages are ignored. With an account, expenses sync to your account like invoices.
- **Sharing:** we do not sell or share your data. No ads, no tracking, no analytics.
- **Deletion:** delete all invoices or your account and all its cloud data from Profile inside the app. Uninstalling removes on-device data.
- **Children:** not directed to children under 13.
- **Contact:** in-app “Contact us”, or https://github.com/Hem797/damani/issues
