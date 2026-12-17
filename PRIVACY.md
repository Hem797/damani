# سياسة الخصوصية — تطبيق ضماني

آخر تحديث: 17 ديسمبر 2026

ضماني تطبيق لحفظ فواتير المشتريات وضماناتها والتذكير قبل انتهائها. نحترم خصوصيتك، وهذي السياسة توضّح وش نحفظ وكيف.

## البيانات اللي يتعامل معها التطبيق
- **الفواتير وبيانات الضمان** اللي تضيفها: اسم المنتج، المتجر، السعر، الضريبة، التاريخ، مدة الضمان، الرقم التسلسلي.
- **طلبات الصيانة** اللي تسجّلها داخل التطبيق.
- **اسمك**، و**إيميلك** إذا أنشأت حساب.
- **المصاريف**: المبلغ واسم المحل والتاريخ والتصنيف، وميزانيتك الشهرية لو حددتها.
- **مواعيد الوثائق (اختياري)**: نوع الوثيقة (مثل الإقامة أو الاستمارة) وتاريخ انتهائها بس، عشان نذكّرك. ما نطلب رقمها ولا صورتها.
- **الصور** (الفاتورة وبطاقة الضمان وصور الأعطال): تنحفظ داخل التطبيق على جوالك بس، وما ترتفع لأي خادم. ونشيل منها موقع التصوير وبيانات الكاميرا. لو أضفنا نسخة سحابية للصور، بنحدّث هذي السياسة قبل ما تشتغل.

## وين تنحفظ
- بدون حساب: كل البيانات على جوالك فقط.
- مع حساب: تنحفظ نسخة من بياناتك (بدون الصور) في Google Firebase (Authentication وCloud Firestore)، عشان ترجع لو غيّرت جوالك. الاتصال مشفّر (HTTPS)، وقواعد قاعدة البيانات تمنع أي حساب غير حسابك من قراءة بياناتك.
- كلمة المرور يتعامل معها Firebase Authentication مباشرة وتنحفظ مشفّرة، وما نقدر نشوفها.
- في أندرويد، بيانات التطبيق ما تدخل في النسخ الاحتياطي التلقائي لـ Google ولا تنتقل تلقائيًا للجوال الجديد (حماية لفواتيرك). تنقلها بملف «النسخة الاحتياطية» من داخل التطبيق أو بحسابك. وهذا الملف مو مشفّر: أي أحد يوصل له يقدر يقراه، فاحفظه في مكان خاص فيك.

## الأذونات
- **الكاميرا**: لمسح رمز QR وتصوير الفاتورة، وقت ما تطلب أنت فقط.
- **الصور**: لاختيار صورة فاتورة من المعرض، أو حفظ بطاقة شاركتها في ألبومك، وقت ما تطلب أنت فقط.
- **Gmail (اختياري)**: صلاحية قراءة فقط (gmail.readonly) وقت ما تضغط «اربط Gmail». ندوّر في إيميلات نون وأمازون وجرير وإكسترا بس، والإيميلات تنقرا وتنحلل على جوالك وما تنحفظ ولا ترتفع لأي خادم. ولا فاتورة تنحفظ إلا بعد ما تراجعها وتضغط «حفظ»، وبعد البحث نلغي الصلاحية. استخدامنا لبيانات Google يلتزم بسياسة Google API Services User Data Policy بما فيها شروط Limited Use.
- **رسائل البنك (اختياري)**: تقدر ترسل لضماني رسالة الشراء بنفسك (لصق، أو مشاركة على أندرويد، أو أتمتة «الاختصارات» على iPhone اللي تجهزها بنفسك).
  - على iPhone ضماني ما يقدر يقرا رسائلك أبد.
  - على أندرويد، لو شغّلت «التسجيل التلقائي» ووافقت على الشرح وأعطيت إذن الرسائل، ضماني يقرا رسائل SMS الجديدة اللي توصلك، حتى لو التطبيق مقفل أو ما تستخدمه، لغرض واحد: يسجّل مشترياتك. الرسائل القديمة ما يقدر يشوفها. وهو مطفي لين تشغّله، وتوقفه متى ما تبي من نفس الصفحة أو من إعدادات الجوال.
  - الرسالة تنقرا على جوالك وما ينحفظ منها إلا المبلغ واسم المحل والتاريخ والتصنيف — بدون نص الرسالة ولا رقم البطاقة ولا الرصيد. رسائل رموز التحقق والحوالات والإيداعات والإعلانات ورسائل الناس تتجاهل وما ينحفظ منها شي. ومع حساب، ترتفع المصاريف لحسابك مثل الفواتير.
- **التنبيهات**: لتذكيرك قبل انتهاء الضمان ومهلة الاسترجاع ووثائقك، ولما تقرّب من ميزانيتك. التنبيهات تُجدول على جوالك.
- **البصمة / Face ID**: لقفل التطبيق. التحقق يتم بالكامل عن طريق نظام الجوال، وما يوصل التطبيق أي بيانات منه.

## المشاركة
ما نبيع بياناتك ولا نشاركها مع أي جهة، وما في التطبيق إعلانات ولا أدوات تتبّع أو تحليلات.
لما ترسل طلب صيانة للمتجر، التطبيق يفتح واتساب أو البريد برسالة جاهزة، وأنت اللي ترسلها.

## حذف البيانات
- «حسابي ← تسجيل الخروج»: يمسح بيانات الحساب وصوره من الجوال، وتبقى البيانات في حسابك (الصور على الجوال بس، فاحفظ نسخة احتياطية قبلها لو تحتاجها).
- «حسابي ← حذف كل الفواتير»: يحذف فواتيرك وطلباتك ومصاريفك من جوالك ومن حسابك. ومواعيد الوثائق تحذفها من صفحتها.
- «حسابي ← حذف الحساب»: يحذف حسابك وكل بياناته من السحابة نهائيًا.
- حذف التطبيق يحذف كل البيانات المحفوظة على الجوال.

## طلب حذف الحساب
حذفت التطبيق، أو ما تقدر تدخل حسابك؟ تقدر تطلب حذف حسابك وكل بياناته بدون التطبيق:
1. أرسل لنا من نفس الإيميل اللي سجلت فيه، وعنوان الرسالة «حذف حساب ضماني». إيميل الدعم مكتوب في صفحة ضماني في المتجر.
2. نتأكد إنك صاحب الحساب، ونحذف حسابك وفواتيرك وطلباتك ومصاريفك ومواعيد وثائقك من السحابة خلال 30 يوم، ونرد عليك لما يتم.

لا تكتب إيميلك ولا أي معلومة خاصة في صفحة GitHub، لأنها عامة.

## الأطفال
التطبيق غير موجّه للأطفال دون 13 سنة، وما نجمع بيانات منهم عن قصد.

## التواصل
لأي سؤال عن الخصوصية: من داخل التطبيق «حسابي ← تواصل معنا»، أو عبر صفحة المشروع: https://github.com/Hem797/damani/issues

---

# Privacy Policy — Damani

Last updated: December 17, 2026

Damani helps you keep purchase invoices and warranties and reminds you before they expire.

- **Data handled:** invoices and warranty details you enter, repair requests, expenses (amount, merchant, date, category) and an optional monthly budget, optional document reminders (document type and expiry date only, never its number or a photo), your name, and your email if you create an account. Photos (invoices, warranty cards, repair photos) stay on your device only and are never uploaded; their location and camera details are removed. If we add cloud photo backup, this policy will be updated before it is turned on.
- **Storage:** without an account, everything stays on your device. With an account, a copy of your data (without photos) is stored in Google Firebase (Authentication, Cloud Firestore), encrypted in transit; security rules allow only your account to read or write your data. Deleting your account deletes all of its cloud data. Passwords are handled by Firebase Authentication and are never visible to us. On Android, app data is excluded from Google's automatic backup and device transfer; move it with the in-app backup file (not encrypted, so keep it somewhere private) or your account.
- **Permissions:** camera (scan QR / photograph invoices, on request), photos (pick an invoice image, or save a card you shared, on request), notifications (local reminders for warranties, return periods, documents and your budget), biometrics (app lock, handled entirely by the OS), Gmail (optional, read-only `gmail.readonly`, only when you tap "Connect Gmail"; only emails from Noon, Amazon, Jarir and eXtra are searched, parsed on your device, never stored or uploaded; nothing is saved until you review and confirm each invoice; access is revoked after each search; use of Google user data complies with the Google API Services User Data Policy, including the Limited Use requirements).
- **Bank SMS (optional):** you can hand Damani a purchase message yourself (paste, Android share, or an iPhone Shortcuts automation you set up). On iPhone, Damani can never read your messages. On Android, if you turn on automatic logging, agree to the in-app explanation and grant the SMS permission, Damani reads new incoming SMS messages, even when the app is closed or not in use, for one purpose: logging your purchases. It cannot see older messages, it is off until you turn it on, and you can turn it off at any time on the same page or in your phone’s settings. Messages are parsed on your device; only the amount, merchant name, date and category are kept — never the message text, card number or balance. OTP, transfer, deposit, advertising and personal messages are ignored and nothing from them is saved. With an account, expenses sync to your account like invoices.
- **Sharing:** we do not sell or share your data. No ads, no tracking, no analytics.
- **Deletion:** delete all invoices, repair requests and expenses, or your account and all its cloud data, from Profile inside the app. Delete a document reminder from its own page. Signing out removes the account's data and photos from the device. Uninstalling removes on-device data.
- **Children:** not directed to children under 13.
- **Contact:** in-app “Contact us”, or https://github.com/Hem797/damani/issues

## Request account deletion
Uninstalled Damani, or can’t sign in? You can ask us to delete your Damani account and its data without the app:
1. Email us from the address you signed up with, with the subject “Delete Damani account”. The support email is on Damani’s store page.
2. We confirm you own the account, then delete the account, invoices, repair requests, expenses and document reminders from the cloud within 30 days, and reply when it’s done.

Don’t post your email or anything private on the GitHub page, because it’s public.
