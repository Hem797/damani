/// تنظيف النصوص اللي يكتبها المستخدم أو تجي من ملف/سحابة (القاعدة 14).
///
/// يشيل رموز التحكم ورموز الاتجاه المخفية (اللي ممكن تقلب شكل النص وتخدع القارئ)،
/// ويجمع المسافات المتكررة في مسافة وحدة، ويقص النص على حد أقصى بعدد الحروف.
library;

import 'package:flutter/services.dart';

/// رموز التحكم (C0 و C1 ما عدا السطر الجديد والتاب) ورموز الاتجاه:
/// LRM/RLM، و LRE..RLO (U+202A–U+202E)، و LRI..PDI (U+2066–U+2069)، و ALM، و zero-width no-break،
/// والمسافة الصفرية U+200B و U+2060–2064، ورموز الوسوم المخفية U+E0000–E007F.
/// (U+200C و U+200D يبقون: يحتاجهم الكتابة العربية/الفارسية والإيموجي.)
/// ومعها «نص إيموجي» (surrogate بدون نصفه الثاني، D800–DFFF): Flutter يرمي خطأ لما يرسمه، فالشاشة كلها توقف.
final controlAndBidi = RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B\u200E\u200F\u202A-\u202E\u2060-\u2064\u2066-\u2069\u061C\uFEFF\\u{D800}-\\u{DFFF}\u{E0000}-\u{E007F}]', unicode: true);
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

/// كل مسافات متتالية تصير وحدة، وكل أسطر متتالية سطر واحد. لازم قبل أي تحليل لنص جاي من برا (رسالة، إيميل):
/// `\s*` ورا بعض في RegExp تجرّب كل التقسيمات، فرسالة فيها 900 مسافة كانت تعلّق التطبيق ثواني، و4000 تعلّقه للأبد.
String squeeze(String s) => s.replaceAll(RegExp(r'[^\S\n\r]+'), ' ').replaceAll(RegExp(r' ?[\n\r]\s*'), '\n');

/// مثل [cleanText] لكن يرجّع null بدل النص الفاضي (للحقول الاختيارية).
String? cleanOptional(String? raw, {int max = 80}) {
  final s = cleanText(raw, max: max);
  return s.isEmpty ? null : s;
}

/// مثل [cleanText] لكن الحد بوحدات UTF-16 (نفس size() في firestore.rules): الإيموجي ينحسب 2.
/// للحقول اللي حدها في القواعد نفس حدها هنا (اسم الحساب ومحل المصروف): بدونه، اسم كله إيموجي
/// يرفضه السيرفر ويوقف رفع كل التعديلات الثانية معه.
String cleanShort(String? raw, {required int max}) {
  final s = cleanText(raw, max: max);
  if (s.length <= max) return s;
  final end = (s.codeUnitAt(max - 1) & 0xFC00) == 0xD800 ? max - 1 : max; // ما نقص إيموجي من النص
  return s.substring(0, end).trim();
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

// ─────────────────────────────── الأرقام العربية ───────────────────────────────

/// يحوّل الأرقام العربية (٠١٢٣٤٥٦٧٨٩) والفارسية (۰۱۲۳۴۵۶۷۸۹) لأرقام إنجليزية،
/// والفاصلة العشرية العربية (٫) لنقطة، وفاصل الآلاف (٬) لفاصلة. كل حرف يقابله حرف، فطول النص ما يتغيّر.
String toLatinDigits(String s) {
  if (!_easternDigits.hasMatch(s)) return s;
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if (r == 0x066B) {
      b.write('.');
    } else if (r == 0x066C) {
      b.write(',');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

final _easternDigits = RegExp('[\u0660-\u066C\u06F0-\u06F9]');

/// يحوّل الأرقام العربية لإنجليزية وقت الكتابة (في كل الخانات، ما عدا كلمة المرور).
class LatinDigitsFormatter extends TextInputFormatter {
  const LatinDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = toLatinDigits(newValue.text);
    if (text == newValue.text) return newValue;
    // التحويل حرف بحرف (ما فيه أرقام برا المستوى الأساسي)، فمكان المؤشر يبقى نفسه
    return newValue.copyWith(text: text);
  }
}

/// لخانات الأرقام: نفس التحويل + يسمح بالأرقام والنقطة بس (نقطة وحدة).
class DecimalDigitsFormatter extends TextInputFormatter {
  const DecimalDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = toLatinDigits(newValue.text).replaceAll(',', '');
    text = text.replaceAll(RegExp(r'[^0-9.]'), '');
    final dot = text.indexOf('.');
    if (dot != -1) text = text.substring(0, dot + 1) + text.substring(dot + 1).replaceAll('.', '');
    if (text == newValue.text) return newValue;
    final offset = (newValue.selection.baseOffset - (newValue.text.length - text.length)).clamp(0, text.length);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: offset));
  }
}

/// لخانات الأعداد الصحيحة (مثل عدد الأيام): أرقام بس.
class IntDigitsFormatter extends TextInputFormatter {
  const IntDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = toLatinDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (text == newValue.text) return newValue;
    final offset = (newValue.selection.baseOffset - (newValue.text.length - text.length)).clamp(0, text.length);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: offset));
  }
}
