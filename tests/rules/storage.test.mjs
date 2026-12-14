// اختبارات storage.rules (القاعدة 6 و10): صور كل مستخدم له بس، والافتراضي المنع.
// التشغيل: npm --prefix tests/rules test (يشغّل محاكي Firestore و Storage).
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { deleteObject, getBytes, listAll, ref, uploadBytes } from 'firebase/storage';

let env;
const jpeg = { contentType: 'image/jpeg' };
const small = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: `demo-damani-storage-${Math.random().toString(36).slice(2, 8)}`,
    storage: { rules: readFileSync(new URL('../../storage.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await uploadBytes(ref(ctx.storage(), 'users/alice/images/1733990000123.jpg'), small, jpeg);
  });
});

const as = (uid, provider = 'password') => env.authenticatedContext(uid, { firebase: { sign_in_provider: provider } }).storage();
const alice = () => as('alice');
const bob = () => as('bob');
const guest = () => env.unauthenticatedContext().storage();

describe('صاحب الحساب', () => {
  test('يرفع صورة ويقرأها ويحذفها', async () => {
    const s = alice();
    await assertSucceeds(uploadBytes(ref(s, 'users/alice/images/1733990000999.jpg'), small, jpeg));
    await assertSucceeds(getBytes(ref(s, 'users/alice/images/1733990000123.jpg')));
    await assertSucceeds(deleteObject(ref(s, 'users/alice/images/1733990000123.jpg')));
  });

  test('png و heic و webp مقبولة', async () => {
    const s = alice();
    await assertSucceeds(uploadBytes(ref(s, 'users/alice/images/a1.png'), small, { contentType: 'image/png' }));
    await assertSucceeds(uploadBytes(ref(s, 'users/alice/images/a2.heic'), small, { contentType: 'image/heic' }));
    await assertSucceeds(uploadBytes(ref(s, 'users/alice/images/a3.webp'), small, { contentType: 'image/webp' }));
  });

  test('ما ينكتب فوق صورة موجودة', async () => {
    await assertFails(uploadBytes(ref(alice(), 'users/alice/images/1733990000123.jpg'), small, jpeg));
  });

  test('ملفات مو صور أو كبيرة أو فاضية تنرفض', async () => {
    const s = alice();
    await assertFails(uploadBytes(ref(s, 'users/alice/images/x.html'), small, { contentType: 'text/html' }));
    await assertFails(uploadBytes(ref(s, 'users/alice/images/x.jpg'), small, { contentType: 'application/javascript' }));
    await assertFails(uploadBytes(ref(s, 'users/alice/images/big.jpg'), new Uint8Array(5 * 1024 * 1024 + 1), jpeg));
    await assertFails(uploadBytes(ref(s, 'users/alice/images/empty.jpg'), new Uint8Array(0), jpeg));
  });

  test('أسماء ملفات غريبة تنرفض', async () => {
    const s = alice();
    for (const name of ['a b.jpg', 'x.jpeg.exe', 'noext', "a';DROP.jpg", 'x'.repeat(81) + '.jpg']) {
      await assertFails(uploadBytes(ref(s, `users/alice/images/${name}`), small, jpeg));
    }
  });

  test('مسار برا images ممنوع حتى لصاحب الحساب', async () => {
    await assertFails(uploadBytes(ref(alice(), 'users/alice/other/1.jpg'), small, jpeg));
    await assertFails(uploadBytes(ref(alice(), 'users/alice/images/sub/1.jpg'), small, jpeg));
    await assertFails(uploadBytes(ref(alice(), 'public/1.jpg'), small, jpeg));
  });

  test('ما يقدر يسرد الملفات (حتى ملفاته)', async () => {
    await assertFails(listAll(ref(alice(), 'users/alice/images')));
  });
});

describe('مستخدم ثاني', () => {
  test('ما يقرأ ولا يرفع ولا يحذف صور غيره', async () => {
    const s = bob();
    await assertFails(getBytes(ref(s, 'users/alice/images/1733990000123.jpg')));
    await assertFails(uploadBytes(ref(s, 'users/alice/images/1733990000777.jpg'), small, jpeg));
    await assertFails(deleteObject(ref(s, 'users/alice/images/1733990000123.jpg')));
    await assertFails(listAll(ref(s, 'users')));
  });
});

describe('بدون تسجيل دخول أو بتوكن ثاني', () => {
  test('ممنوع من كل شي', async () => {
    const s = guest();
    await assertFails(getBytes(ref(s, 'users/alice/images/1733990000123.jpg')));
    await assertFails(uploadBytes(ref(s, 'users/alice/images/1733990000777.jpg'), small, jpeg));
  });

  test('توكن مجهول أو مخصص ما يكفي', async () => {
    for (const provider of ['anonymous', 'custom']) {
      await assertFails(getBytes(ref(as('alice', provider), 'users/alice/images/1733990000123.jpg')));
    }
  });
});
