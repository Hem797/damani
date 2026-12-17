/// لغة التطبيق: عربي أو إنجليزي («حسابي ← اللغة»).
///
/// كل نص ينعرض للمستخدم ينكتب باللغتين جنب بعض: `tr('حفظ', 'Save')`، فما تنضاف شاشة وتنسى لغة
/// (test/language_test.dart يمسك أي نص عربي ينعرض وهو برا `tr`).
library;

class Lang {
  Lang._();

  /// تتغير من store.setLanguage بس.
  static bool en = false;
  static String get code => en ? 'en' : 'ar';
}

String tr(String ar, String en) => Lang.en ? en : ar;

/// عدد مع كلمته بالإنجليزي: «1 invoice»، «5 invoices».
String nEn(int n, String one, [String? many]) => '$n ${n == 1 ? one : many ?? '${one}s'}';

/// قيم تنحفظ بالعربي دايمًا (في الجوال والسحابة، وقواعد Firestore تقبلها كذا)، وتتغير وقت العرض بس.
/// فلو غيّر المستخدم اللغة، أو عنده جوالين بلغتين، بياناته تبقى وحدة.
String label(String stored) => Lang.en ? labelsEn[stored] ?? stored : stored;

const labelsEn = <String, String>{
  // فئات المنتجات
  'إلكترونيات': 'Electronics',
  'أجهزة منزلية': 'Home appliances',
  'أثاث': 'Furniture',
  'ملابس': 'Clothing',
  'أخرى': 'Other',
  'غير محدد': 'Not specified',
  // تصنيف المصاريف
  'بقالة': 'Groceries',
  'مطاعم وقهوة': 'Dining & coffee',
  'وقود وسيارة': 'Fuel & car',
  'تسوق': 'Shopping',
  'صحة': 'Health',
  'فواتير واشتراكات': 'Bills & subscriptions',
  'سفر ومواصلات': 'Travel & transport',
  'ترفيه': 'Entertainment',
  'غير معروف': 'Unknown',
  // الوثائق
  'استمارة السيارة': 'Car registration',
  'تأمين السيارة': 'Car insurance',
  'رخصة القيادة': 'Driving license',
  'الإقامة': 'Residence permit (Iqama)',
  'جواز السفر': 'Passport',
  // طلب الضمان
  'لا يعمل': 'Not working',
  'صوت مرتفع': 'Too noisy',
  'عطل في الشاشة': 'Screen fault',
  'مشكلة في البطارية': 'Battery problem',
  'تسريب': 'Leaking',
  'واتساب': 'WhatsApp',
  'البريد': 'Email',
  'نسخ النص': 'Copied text',
  'بدون اسم': 'Unnamed',
  // متاجر الاستيراد من الإيميل
  'نون': 'noon',
  'أمازون': 'Amazon',
  'جرير': 'Jarir',
  'إكسترا': 'eXtra',
};
