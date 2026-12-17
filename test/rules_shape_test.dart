// الحقول اللي يرسلها التطبيق للسحابة (بعد شيل مسارات الصور) لازم تطابق اللي تسمح فيه firestore.rules بالضبط،
// عشان أي حقل جديد في النموذج ما ينرفض بصمت من القاعدة (أو تنفتح القاعدة بدون قصد).
import 'dart:io';

import 'package:damani/data/cloud.dart';
import 'package:damani/data/store.dart';
import 'package:flutter_test/flutter_test.dart';

Set<String> allowed(String rules, String fn) {
  final body = RegExp('function $fn\\(.*?\\{(.*?)\\n    \\}', dotAll: true).firstMatch(rules)!.group(1)!;
  final list = RegExp(r'hasOnly\(\[(.*?)\]\)', dotAll: true).firstMatch(body)!.group(1)!;
  return {for (final m in RegExp(r"'([a-zA-Z]+)'").allMatches(list)) m.group(1)!};
}

void main() {
  final rules = File('firestore.rules').readAsStringSync();

  test('حقول الفاتورة = المسموح في validProduct', () {
    final p = Product(id: '1', name: 'a', store: 'b', category: 'c', price: 1, purchased: DateTime(2026), warrantyMonths: 12, addedAt: DateTime(2026));
    // updatedAt ينضاف وقت الرفع (من ساعة السيرفر) — حد الكتابة في القواعد
    // وأسماء الصور في السحابة (الميزة 2) تنضاف لما الصورة ترتفع
    expect({...Cloud.toCloud(p.toJson()).keys, 'updatedAt', 'invoiceImageRef', 'warrantyImageRef'}, allowed(rules, 'validProduct'));
  });

  test('حقول طلب الضمان = المسموح في validClaim', () {
    final c = Claim(id: '1', productId: '1', issue: 'a', description: '', via: 'b', createdAt: DateTime(2026));
    expect({...Cloud.toCloud(c.toJson()).keys, 'updatedAt', 'imageRefs'}, allowed(rules, 'validClaim'));
  });

  test('حقول المصروف = المسموح في validExpense، والتصنيفات نفسها', () {
    final e = Expense(id: 'e1', amount: 10, merchant: 'X', category: 'بقالة', date: DateTime(2026));
    expect({...Cloud.toCloud(e.toJson()).keys, 'updatedAt'}, allowed(rules, 'validExpense'));
    for (final c in ExpenseCategory.all) {
      expect(rules, contains("'$c'"), reason: c);
    }
  });

  test('حقول الوثيقة = المسموح في validDocument، والأنواع نفسها', () {
    final d = OfficialDoc(id: 'd1', kind: OfficialDoc.kinds.first, expires: DateTime(2027));
    expect({...Cloud.toCloud(d.toJson()).keys, 'updatedAt'}, allowed(rules, 'validDocument'));
    for (final k in OfficialDoc.kinds) {
      expect(rules, contains("'$k'"), reason: k);
    }
  });
}
