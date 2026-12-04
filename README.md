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

## تشغيل المشروع

1. ثبّت Flutter (الإصدار 3.27 أو أحدث): https://docs.flutter.dev/get-started/install
2. انسخ المستودع وثبّت الحزم:

```bash
git clone <رابط المستودع>
cd damani_app
flutter pub get
```

3. شغّل التطبيق على جهاز أندرويد أو المحاكي:

```bash
flutter run
```

أو جرّبه بسرعة في المتصفح: `flutter run -d chrome`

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
├── data/demo_data.dart    ← البيانات التجريبية + قراءة رمز QR الضريبي (ZATCA TLV)
├── widgets/ui.dart        ← المكونات المشتركة: الأزرار، البطاقات، الشارات، الرسوم البيانية
└── screens/               ← الشاشات
```

- الواجهة عربية بالكامل واتجاهها من اليمين لليسار (RTL).
- الخط: IBM Plex Sans Arabic (موجود داخل `assets/fonts`).
- الأيقونات: Material Icons المدمجة في Flutter.

## طريقة العمل كفريق على GitHub

1. قبل ما تبدأ: `git pull` عشان تجيب آخر تعديلات زميلك.
2. سوّ فرع لكل ميزة: `git checkout -b feature/اسم-الميزة`
3. بعد التعديل: `git add . && git commit -m "وصف التعديل"` ثم `git push -u origin feature/اسم-الميزة`
4. افتح **Pull Request** في GitHub، وزميلك يراجعه ويدمجه في `main`.

## المراحل القادمة

- [ ] مسح QR حقيقي بالكاميرا (`mobile_scanner`) وقراءة البيانات بـ `DemoData.parseZatcaQr`
- [ ] حفظ الفواتير محليًا (`sqflite`)
- [ ] تنبيهات قبل انتهاء الضمان (`flutter_local_notifications`)
- [ ] تسجيل الدخول برقم الجوال (Firebase Auth)
- [ ] تصدير التقرير PDF وملف طلب الضمان (`pdf` + `share_plus`)
