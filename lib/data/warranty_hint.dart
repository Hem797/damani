import 'bank_sms.dart';

/// من رسالة البنك إلى ضمان: أي عملية شراء تستاهل نسأل «تبي تحفظ ضمانها؟».
class WarrantyHint {
  WarrantyHint._();

  /// أقل من كذا غالبًا ما عليه ضمان (كيبل، قرطاسية).
  static const minAmount = 200.0;

  /// ما نسأل عن شي قديم: فاتورته غالبًا ضاعت.
  static const maxAge = Duration(days: 14);

  /// محلات تبيع أجهزة أو أثاث.
  static const _stores = [
    'جرير', 'jarir', 'اكسترا', 'extra', 'ساكو', 'saco', 'ايكيا', 'ikea', 'هوم سنتر', 'home centre', 'home center', 'هوم بوكس', 'home box',
    'المنيع', 'almanea', 'al manea', 'الشتاء والصيف', 'بلاك بوكس', 'black box', 'blackbox', 'ابل ستور', 'apple store', 'ميداس', 'midas',
    'امازون', 'amazon', 'نون', 'noon', 'سامسونج', 'samsung', 'هواوي', 'huawei', 'شاومي', 'xiaomi', 'اكسيوم', 'axiom',
    'الكترونيات', 'electronics', 'اجهزه', 'appliances', 'اثاث', 'مفروشات', 'furniture', 'مكيفات', 'كمبيوتر', 'computer', 'جوالات', 'mobiles',
  ];

  static bool worth(Expense e) => e.source == 'sms' && e.amount >= minAmount && ExpenseCategorizer.mentions(e.merchant, _stores);
}
