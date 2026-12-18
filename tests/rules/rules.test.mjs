// اختبارات firestore.rules (القاعدة 6 و10): كل دور له اختبار، والافتراضي المنع.
// التشغيل (يحتاج Java و firebase-tools):  npm --prefix tests/rules ci && npm --prefix tests/rules test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, collectionGroup, deleteDoc, deleteField, doc, getDoc, getDocs, collection, query, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';

let env;

const product = (over = {}) => ({
  id: 'p1',
  name: 'شاشة ألعاب',
  store: 'عالم التقنية',
  category: 'إلكترونيات',
  price: 1149,
  vat: 149.87,
  purchased: '2026-11-17T00:00:00.000',
  addedAt: '2026-11-17T00:00:00.000',
  warrantyMonths: 24,
  returnDays: 7,
  invoiceNo: 'INV-1',
  vatNo: '310122393500003',
  serial: null,
  reminders: [30, 7, 1],
  fromQr: true,
  updatedAt: serverTimestamp(),
  ...over,
});

const claim = (over = {}) => ({
  id: 'c1',
  productId: 'p1',
  issue: 'ما يشتغل',
  description: 'طفت فجأة',
  via: 'واتساب',
  createdAt: '2026-11-20T00:00:00.000',
  stage: 1,
  updatedAt: serverTimestamp(),
  ...over,
});

before(async () => {
  env = await initializeTestEnvironment({
    // معرّف مختلف لكل تشغيل عشان التشغيلات المتوازية ما تمسح بيانات بعض
    projectId: `demo-damani-rules-${Math.random().toString(36).slice(2, 8)}`,
    firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/alice'), { name: 'Alice' });
    await setDoc(doc(db, 'users/alice/products/p1'), product());
    await setDoc(doc(db, 'users/alice/claims/c1'), claim());
  });
});

// توكن مثل اللي يطلعه Firebase Auth بعد الدخول بالإيميل وكلمة المرور
const as = (uid, provider = 'password') => env.authenticatedContext(uid, { firebase: { sign_in_provider: provider } }).firestore();
const alice = () => as('alice');
const bob = () => as('bob');
const guest = () => env.unauthenticatedContext().firestore();

describe('صاحب الحساب', () => {
  test('يقرأ ويكتب ويحذف بياناته', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'users/alice')));
    await assertSucceeds(getDocs(collection(alice(), 'users/alice/products')));
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/products/p2'), product({ id: 'p2' })));
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/claims/c2'), claim({ id: 'c2' })));
    await assertSucceeds(setDoc(doc(alice(), 'users/alice'), { name: 'أليس', updatedAt: serverTimestamp() }, { merge: true }));
    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice/products/p1')));
    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice')));
  });

  test('حقل زايد أو ناقص أو بنوع غلط ينرفض', async () => {
    const db = alice();
    await assertFails(setDoc(doc(db, 'users/alice/products/p2'), product({ id: 'p2', isAdmin: true })));
    const { name, ...noName } = product({ id: 'p3' });
    await assertFails(setDoc(doc(db, 'users/alice/products/p3'), noName));
    await assertFails(setDoc(doc(db, 'users/alice/products/p4'), product({ id: 'p4', price: '100' })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p5'), product({ id: 'p5', price: -1 })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p6'), product({ id: 'p6', warrantyMonths: 1.5 })));
    await assertFails(setDoc(doc(db, 'users/alice/claims/c2'), claim({ id: 'c2', stage: 'done' })));
    await assertFails(setDoc(doc(db, 'users/alice'), { name: 'x', role: 'admin' }));
  });

  test('النصوص الطويلة تنرفض', async () => {
    const db = alice();
    await assertFails(setDoc(doc(db, 'users/alice/products/p2'), product({ id: 'p2', name: 'x'.repeat(201) })));
    await assertFails(setDoc(doc(db, 'users/alice/claims/c2'), claim({ id: 'c2', description: 'x'.repeat(1001) })));
    await assertFails(setDoc(doc(db, 'users/alice'), { name: 'x'.repeat(81) }));
    await assertFails(setDoc(doc(db, 'users/alice/claims/c3'), claim({ id: 'c3', images: Array(21).fill('a') })));
  });

  test('ما فيه قوائم مفتوحة ولا حقول مسارات (حماية الحصة المجانية)', async () => {
    const db = alice();
    const big = 'x'.repeat(90000);
    await assertFails(setDoc(doc(db, 'users/alice/products/p2'), product({ id: 'p2', reminders: [big] })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p3'), product({ id: 'p3', reminders: [{ a: big }] })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p4'), product({ id: 'p4', reminders: [2] })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p5'), product({ id: 'p5', reminders: [1, 7, 30, 1] })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p6'), product({ id: 'p6', invoiceImage: big })));
    await assertFails(setDoc(doc(db, 'users/alice/claims/c2'), claim({ id: 'c2', images: [big] })));
    await assertFails(setDoc(doc(db, 'users/alice/products/p7'), product({ id: 'p7', vat: 1e9 })));
    await assertFails(setDoc(doc(db, 'users/alice/claims/c3'), claim({ id: 'c3', stage: 5 })));
    await assertFails(setDoc(doc(db, 'users/alice/claims/c4'), claim({ id: 'c4', productId: 'a/b' })));
    await assertSucceeds(setDoc(doc(db, 'users/alice/products/p8'), product({ id: 'p8', reminders: [] })));
  });

  test('رقم المستند لازم يطابق id', async () => {
    await assertFails(setDoc(doc(alice(), 'users/alice/products/p9'), product({ id: 'other' })));
  });

  test('مجموعة غير معروفة ممنوعة', async () => {
    await assertFails(setDoc(doc(alice(), 'users/alice/secrets/x'), { id: 'x' }));
    await assertFails(getDoc(doc(alice(), 'users/alice/secrets/x')));
  });
});

describe('مستخدم ثاني', () => {
  test('ما يقرأ ولا يكتب ولا يحذف بيانات غيره', async () => {
    const db = bob();
    await assertFails(getDoc(doc(db, 'users/alice')));
    await assertFails(getDoc(doc(db, 'users/alice/products/p1')));
    await assertFails(getDocs(collection(db, 'users/alice/claims')));
    await assertFails(setDoc(doc(db, 'users/alice/products/p2'), product({ id: 'p2' })));
    await assertFails(updateDoc(doc(db, 'users/alice'), { name: 'hacked' }));
    await assertFails(deleteDoc(doc(db, 'users/alice/products/p1')));
  });
});

describe('بدون تسجيل دخول', () => {
  test('ممنوع من كل شي', async () => {
    const db = guest();
    await assertFails(getDoc(doc(db, 'users/alice')));
    await assertFails(getDoc(doc(db, 'users/alice/products/p1')));
    await assertFails(setDoc(doc(db, 'users/alice/products/p2'), product({ id: 'p2' })));
  });
});

describe('الافتراضي المنع', () => {
  test('أي مسار برا users/{uid} ممنوع حتى لصاحب حساب', async () => {
    await assertFails(getDoc(doc(alice(), 'config/app')));
    await assertFails(setDoc(doc(alice(), 'public/x'), { a: 1 }));
    await assertFails(getDocs(collection(alice(), 'users')));
  });
});

describe('حد الكتابة (ضد الإغراق)', () => {
  test('updatedAt لازم يكون وقت السيرفر — ما ينزوّر ولا ينحذف', async () => {
    const db = alice();
    const { updatedAt, ...noTime } = product({ id: 'r1' });
    await assertFails(setDoc(doc(db, 'users/alice/products/r1'), noTime));
    await assertFails(setDoc(doc(db, 'users/alice/products/r2'), product({ id: 'r2', updatedAt: Timestamp.fromMillis(Date.now() + 60_000) })));
    await assertFails(setDoc(doc(db, 'users/alice/claims/r3'), claim({ id: 'r3', updatedAt: 'now' })));
  });

  test('نفس المستند ما ينكتب مرتين ورا بعض', async () => {
    const db = alice();
    await assertSucceeds(setDoc(doc(db, 'users/alice/products/r4'), product({ id: 'r4' })));
    await assertFails(setDoc(doc(db, 'users/alice/products/r4'), product({ id: 'r4', name: 'تعديل سريع' })));
  });

  test('المستندات القديمة (بدون updatedAt) تقبل أول تعديل', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const { updatedAt, ...old } = product({ id: 'r5' });
      await setDoc(doc(ctx.firestore(), 'users/alice/products/r5'), old);
    });
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/products/r5'), product({ id: 'r5', name: 'محدّث' })));
  });
});

describe('التوكن (JWT)', () => {
  test('توكن بطريقة دخول ثانية (مجهول أو مخصص) ما يكفي حتى لو نفس الرقم', async () => {
    for (const provider of ['anonymous', 'custom']) {
      const db = as('alice', provider);
      await assertFails(getDoc(doc(db, 'users/alice/products/p1')));
      await assertFails(setDoc(doc(db, 'users/alice/products/t1'), product({ id: 't1' })));
    }
  });
});

describe('الحقن (مثل SQL injection) وكشف القاعدة', () => {
  test('أرقام مستندات فيها رموز أو مسارات تنرفض', async () => {
    const db = alice();
    for (const id of ["p1' OR '1'='1", 'p1;DROP', 'a.b', '$where', 'x'.repeat(65)]) { // (".." يرفضه Firestore نفسه قبل القواعد)
      await assertFails(setDoc(doc(db, `users/alice/products/${encodeURIComponent(id)}`), product({ id })));
    }
  });

  test('نص فيه أوامر ينحفظ كنص عادي بس (ما ينفّذ شي)', async () => {
    const db = alice();
    const evil = "'; DROP TABLE users; -- <script>alert(1)</script> {$ne: null}";
    await assertSucceeds(setDoc(doc(db, 'users/alice/products/i1'), product({ id: 'i1', name: evil })));
    const snap = await getDoc(doc(db, 'users/alice/products/i1'));
    if (snap.data().name !== evil) throw new Error('changed');
  });

  test('ما يقدر يسرد المستخدمين ولا يبحث في كل الحسابات', async () => {
    await assertFails(getDocs(collection(alice(), 'users')));
    await assertFails(getDocs(query(collectionGroup(alice(), 'products'))));
    await assertFails(getDocs(query(collectionGroup(alice(), 'claims'))));
    await assertFails(getDocs(query(collectionGroup(guest(), 'products'))));
  });
});

describe('أسماء صور النسخة الاحتياطية', () => {
  test('اسم ملف صحيح مقبول، ومسار أو رابط أو اسم غريب ينرفض', async () => {
    const db = alice();
    await assertSucceeds(setDoc(doc(db, 'users/alice/products/m1'), product({ id: 'm1', invoiceImageRef: '1733990000123.jpg', warrantyImageRef: null })));
    await assertSucceeds(setDoc(doc(db, 'users/alice/claims/m2'), claim({ id: 'm2', imageRefs: ['a1.png', 'a2.heic'] })));
    for (const bad of ['../bob/images/1.jpg', 'https://evil.example/x.jpg', '/var/mobile/a.jpg', 'a b.jpg', 'x'.repeat(90) + '.jpg', 12]) {
      await assertFails(setDoc(doc(db, 'users/alice/products/m3'), product({ id: 'm3', invoiceImageRef: bad })));
      await assertFails(setDoc(doc(db, 'users/alice/claims/m4'), claim({ id: 'm4', imageRefs: ['ok.jpg', bad] })));
    }
    await assertFails(setDoc(doc(db, 'users/alice/claims/m5'), claim({ id: 'm5', imageRefs: Array(11).fill('a.jpg') })));
  });
});

describe('المصاريف (رسائل البنك)', () => {
  const expense = (o = {}) => ({ id: 'x1', amount: 45.5, merchant: 'BINDAWOOD', category: 'بقالة', date: '2026-12-14T10:22:00.000', source: 'sms', updatedAt: serverTimestamp(), ...o });

  test('صاحب الحساب يضيف ويقرا ويحذف', async () => {
    const db = alice();
    await assertSucceeds(setDoc(doc(db, 'users/alice/expenses/x1'), expense()));
    await assertSucceeds(getDoc(doc(db, 'users/alice/expenses/x1')));
    await assertSucceeds(deleteDoc(doc(db, 'users/alice/expenses/x1')));
  });

  test('مستخدم ثاني أو بدون دخول ممنوع', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/expenses/x2'), expense({ id: 'x2' })));
    await assertFails(getDoc(doc(bob(), 'users/alice/expenses/x2')));
    await assertFails(setDoc(doc(bob(), 'users/alice/expenses/x3'), expense({ id: 'x3' })));
    await assertFails(getDoc(doc(guest(), 'users/alice/expenses/x2')));
  });

  test('حقول زايدة (رقم بطاقة، رصيد، نص الرسالة) تنرفض', async () => {
    const db = alice();
    for (const extra of [{ card: '1234' }, { balance: 9000 }, { sms: 'شراء ...' }]) {
      await assertFails(setDoc(doc(db, 'users/alice/expenses/x4'), expense({ id: 'x4', ...extra })));
    }
  });

  test('قيم غلط تنرفض', async () => {
    const db = alice();
    for (const bad of [{ amount: 0 }, { amount: -5 }, { amount: 2000000 }, { amount: '45' }, { merchant: '' }, { merchant: 'x'.repeat(61) }, { category: 'hack' }, { source: 'api' }, { id: 'other' }]) {
      await assertFails(setDoc(doc(db, 'users/alice/expenses/x5'), expense({ id: 'x5', ...bad })));
    }
  });
});

describe('الميزانية', () => {
  test('رقم معقول بس، وصاحب الحساب بس', async () => {
    const me = (o) => setDoc(doc(alice(), 'users/alice'), { updatedAt: serverTimestamp(), ...o }, { merge: true });
    await assertSucceeds(me({ budget: 3000 }));
    await assertSucceeds(me({ budget: 0.5 }));
    await assertSucceeds(me({ budget: deleteField() }));
    for (const budget of [0, -1, 1000001, '3000', null, [1]]) await assertFails(me({ budget }));
    await assertFails(setDoc(doc(bob(), 'users/alice'), { budget: 10 }, { merge: true }));
  });
});

describe('مواعيد الوثائق', () => {
  const paper = (o = {}) => ({ id: 'd1', kind: 'جواز السفر', expires: '2027-03-01T00:00:00.000', updatedAt: serverTimestamp(), ...o });

  test('صاحب الحساب يضيف ويقرا ويحذف، وغيره ممنوع', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/documents/d1'), paper()));
    await assertSucceeds(getDocs(collection(alice(), 'users/alice/documents')));
    for (const db of [bob(), guest(), as('alice', 'anonymous')]) {
      await assertFails(getDoc(doc(db, 'users/alice/documents/d1')));
      await assertFails(setDoc(doc(db, 'users/alice/documents/d2'), paper({ id: 'd2' })));
      await assertFails(deleteDoc(doc(db, 'users/alice/documents/d1')));
    }
    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice/documents/d1')));
  });

  test('الهوية تنقبل، والإقامة بعد عشان النسخ القديمة من التطبيق', async () => {
    for (const [id, kind] of [['d4', 'الهوية'], ['d5', 'الإقامة']]) await assertSucceeds(setDoc(doc(alice(), `users/alice/documents/${id}`), paper({ id, kind })));
  });

  test('رقم الوثيقة أو أي حقل زايد ينرفض، والقيم الغلط', async () => {
    const db = alice();
    for (const bad of [{ number: '1234567890' }, { name: 'علي' }, { kind: 'hack' }, { kind: 5 }, { expires: 5 }, { expires: 'x'.repeat(41) }, { id: 'other' }, { updatedAt: Timestamp.fromMillis(0) }]) {
      await assertFails(setDoc(doc(db, 'users/alice/documents/d3'), paper({ id: 'd3', ...bad })));
    }
    const { expires, ...noDate } = paper({ id: 'd3' });
    await assertFails(setDoc(doc(db, 'users/alice/documents/d3'), noDate));
  });
});
