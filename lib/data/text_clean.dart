/// تنظيف النصوص اللي يكتبها المستخدم أو تجي من ملف/سحابة (القاعدة 14).
///
/// يشيل رموز التحكم ورموز الاتجاه المخفية (اللي ممكن تقلب شكل النص وتخدع القارئ)،
/// ويجمع المسافات المتكررة في مسافة وحدة، ويقص النص على حد أقصى بعدد الحروف.
library;

/// رموز التحكم (C0 و C1 ما عدا السطر الجديد والتاب) ورموز الاتجاه:
/// LRM/RLM، و LRE..RLO (U+202A–U+202E)، و LRI..PDI (U+2066–U+2069)، و ALM، و zero-width no-break،
/// والمسافة الصفرية U+200B و U+2060–2064، ورموز الوسوم المخفية U+E0000–E007F.
/// (U+200C و U+200D يبقون: يحتاجهم الكتابة العربية/الفارسية والإيموجي.)
final controlAndBidi = RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B\u200E\u200F\u202A-\u202E\u2060-\u2064\u2066-\u2069\u061C\uFEFF\u{E0000}-\u{E007F}]', unicode: true);
final _spaces = RegExp(r'\s+', unicode: true);
final _inlineSpaces = RegExp(r'[^\S\n]+', unicode: true);

/// نص سطر واحد (اسم، متجر، رقم فاتورة...).
String cleanText(String? raw, {int max = 80}) {
  if (raw == null) return '';
  final s = raw.replaceAll(controlAndBidi, '').replaceAll(_spaces, ' ').trim();
  return _cut(s, max);
}

/// نص فيه أسطر (وصف المشكلة): نفس التنظيف لكن يحافظ على السطر الجديد (بحد 3 أسطر فاضية متتالية).
String cleanMultiline(String? raw, {int max = 300}) {
  if (raw == null) return '';
  final s = raw
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll(controlAndBidi, '')
      .replaceAll(_inlineSpaces, ' ')
      .replaceAll(RegExp(r' *\n *'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  return _cut(s, max);
}

/// مثل [cleanText] لكن يرجّع null بدل النص الفاضي (للحقول الاختيارية).
String? cleanOptional(String? raw, {int max = 80}) {
  final s = cleanText(raw, max: max);
  return s.isEmpty ? null : s;
}

/// يقص بعدد الحروف الفعلية (runes) عشان ما ينقص حرف عربي أو إيموجي من النص.
String _cut(String s, int max) {
  final r = s.runes;
  return r.length <= max ? s : String.fromCharCodes(r.take(max)).trim();
}

/// الحدود المستخدمة في التطبيق (نفس حد الاسم في firestore.rules).
class TextLimits {
  TextLimits._();
  static const name = 80;
  static const store = 80;
  static const invoiceNo = 40;
  static const vatNo = 20;
  static const serial = 60;
  static const description = 300;
  static const label = 40; // الفئة ونوع المشكلة وطريقة الإرسال
  static const email = 254;
}
