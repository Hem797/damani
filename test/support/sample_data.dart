// بيانات تخلي كل بطاقات المصاريف والوثائق ظاهرة (ميزانية متجاوزة، اشتراك، سؤال ضمان، وثيقة قريبة ووثيقة منتهية).
import 'package:damani/data/store.dart';

void fillExpensesAndDocs() {
  final now = DateTime.now();
  store
    ..setBudget(1000)
    ..saveDoc(OfficialDoc(id: 'd1', kind: 'استمارة السيارة', expires: today.add(const Duration(days: 20))))
    ..saveDoc(OfficialDoc(id: 'd2', kind: 'الإقامة', expires: today.subtract(const Duration(days: 400))))
    ..saveDoc(OfficialDoc(id: 'd3', kind: 'جواز السفر', expires: today.add(const Duration(days: 900))));
  for (final i in [0, 30, 60]) {
    store.addExpense(Expense(id: 'n$i', amount: 123456.78, merchant: 'NETFLIX INTERNATIONAL B.V. AMSTERDAM', category: 'فواتير واشتراكات', date: now.subtract(Duration(days: i))));
  }
  store.addExpense(Expense(id: 'j', amount: 98765.43, merchant: 'JARIR MARKETING COMPANY RIYADH OLAYA BRANCH', category: 'تسوق', date: now));
}
