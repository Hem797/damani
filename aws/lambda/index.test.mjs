// اختبارات سيرفر الصور (node --test aws/lambda). بدون مكتبات خارجية.
import assert from 'node:assert/strict';
import { generateKeyPairSync, createSign, X509Certificate } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { beforeEach, describe, test } from 'node:test';
import { _resetLimits, _setCerts, LIMITS, MAX_BYTES, makeHandler, parseRequest, presign, verifyFirebaseToken } from './index.mjs';

const PROJECT = 'damani-qu';
const NOW = Date.UTC(2026, 11, 14, 12, 0, 0);
const t = Math.floor(NOW / 1000);

// شهادة X.509 للاختبار (نفس شكل شهادات Google) — نولّدها بـ openssl، وإذا ما توفر نتخطى اختبارات التوكن.
function makeCert() {
  const dir = mkdtempSync(join(tmpdir(), 'damani-lambda-'));
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  writeFileSync(join(dir, 'k.pem'), privateKey.export({ type: 'pkcs8', format: 'pem' }));
  execFileSync('openssl', ['req', '-new', '-x509', '-key', join(dir, 'k.pem'), '-out', join(dir, 'c.pem'), '-days', '1', '-subj', '/CN=test'], { stdio: 'ignore' });
  const pem = readFileSync(join(dir, 'c.pem'), 'utf8');
  new X509Certificate(pem);
  return { privateKey, pem };
}
const { privateKey, pem } = makeCert();
const other = makeCert();

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
function token(payload = {}, { header = {}, key = privateKey } = {}) {
  const h = b64({ alg: 'RS256', kid: 'k1', typ: 'JWT', ...header });
  const p = b64({
    aud: PROJECT,
    iss: `https://securetoken.google.com/${PROJECT}`,
    sub: 'aliceUid123',
    iat: t - 10,
    exp: t + 3600,
    auth_time: t - 100,
    email_verified: true,
    firebase: { sign_in_provider: 'password' },
    ...payload,
  });
  const sig = createSign('RSA-SHA256').update(`${h}.${p}`).sign(key).toString('base64url');
  return `${h}.${p}.${sig}`;
}

beforeEach(() => {
  _setCerts({ k1: pem });
  _resetLimits();
});

describe('توكن Firebase', () => {
  test('توكن سليم يرجّع uid', async () => {
    assert.equal(await verifyFirebaseToken(token(), PROJECT, NOW), 'aliceUid123');
  });

  const bad = {
    'توقيع بمفتاح ثاني': () => token({}, { key: other.privateKey }),
    'مشروع ثاني': () => token({ aud: 'evil-project' }),
    'مُصدر ثاني': () => token({ iss: 'https://evil.example' }),
    'منتهي': () => token({ exp: t - 3600 }),
    'من المستقبل': () => token({ iat: t + 3600 }),
    'دخول مجهول': () => token({ firebase: { sign_in_provider: 'anonymous' } }),
    'دخول مخصص': () => token({ firebase: { sign_in_provider: 'custom' } }),
    'uid فيه /': () => token({ sub: '../bob' }),
    'uid فاضي': () => token({ sub: '' }),
    'خوارزمية none': () => token({}, { header: { alg: 'none' } }),
    'HS256': () => token({}, { header: { alg: 'HS256' } }),
    'kid مو موجود': () => token({}, { header: { kid: 'zzz' } }),
    'نص عشوائي': () => 'abc.def.ghi',
    'فاضي': () => '',
    'طويل': () => 'a'.repeat(5000),
  };
  for (const [name, make] of Object.entries(bad)) {
    test(`يرفض: ${name}`, async () => {
      await assert.rejects(verifyFirebaseToken(make(), PROJECT, NOW));
    });
  }

  test('تعديل الـ payload بعد التوقيع ينرفض', async () => {
    const [h, , s] = token().split('.');
    const forged = `${h}.${b64({ aud: PROJECT, iss: `https://securetoken.google.com/${PROJECT}`, sub: 'bobUid', iat: t, exp: t + 60, auth_time: t, firebase: { sign_in_provider: 'password' } })}.${s}`;
    await assert.rejects(verifyFirebaseToken(forged, PROJECT, NOW));
  });
});

describe('روابط S3 (SigV4)', () => {
  test('نفس مثال AWS الرسمي للرابط الموقّع', () => {
    // https://docs.aws.amazon.com/AmazonS3/latest/API/sigv4-query-string-auth.html
    const url = presign({
      method: 'GET',
      bucket: 'examplebucket',
      region: 'us-east-1',
      host: 'examplebucket.s3.amazonaws.com',
      key: 'test.txt',
      expires: 86400,
      date: new Date(Date.UTC(2013, 4, 24)),
      creds: { accessKeyId: 'AKIA' + 'IOSFODNN7EXAMPLE', secretAccessKey: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY' },
    });
    assert.match(url, /X-Amz-Signature=aeeed9bbccd4d02ee5c0109b86d86835f995330da4c265957d157751f604d404$/);
  });

  test('التوكن المؤقت حق Lambda يدخل في الرابط', () => {
    const url = presign({ method: 'PUT', bucket: 'b', region: 'eu-central-1', key: 'users/u/images/a.jpg', creds: { accessKeyId: 'X', secretAccessKey: 'Y', sessionToken: 'S/T+=' }, headers: { 'content-length': '10' } });
    assert.match(url, /X-Amz-Security-Token=S%2FT%2B%3D/);
    assert.match(url, /X-Amz-SignedHeaders=content-length%3Bhost/);
  });
});

describe('فحص الطلب', () => {
  const ok = (o) => parseRequest(JSON.stringify(o));
  test('طلبات سليمة', () => {
    ok({ action: 'upload', name: '1733990000123.jpg', contentType: 'image/jpeg', size: 1000 });
    ok({ action: 'download', name: 'a1.png' });
    ok({ action: 'delete', name: 'a1.png' });
  });
  const rejects = {
    'حقل زايد': { action: 'download', name: 'a.jpg', uid: 'bob' },
    'حقل رفع في التنزيل': { action: 'download', name: 'a.jpg', size: 1 },
    'مسار في الاسم': { action: 'download', name: '../bob/images/a.jpg' },
    'اسم فيه مسافة': { action: 'download', name: 'a b.jpg' },
    'امتداد طويل': { action: 'download', name: 'a.jpegx' },
    'نوع مو صورة': { action: 'upload', name: 'a.jpg', contentType: 'text/html', size: 1 },
    'svg': { action: 'upload', name: 'a.svg', contentType: 'image/svg+xml', size: 1 },
    'أكبر من 5 ميقا': { action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: MAX_BYTES + 1 },
    'حجم صفر': { action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 0 },
    'حجم كسري': { action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 1.5 },
    'حجم نص': { action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: '100' },
    'عملية غريبة': { action: 'list', name: 'a.jpg' },
    'قائمة': [],
  };
  for (const [name, body] of Object.entries(rejects)) {
    test(`يرفض: ${name}`, () => assert.throws(() => ok(body)));
  }
  test('جسم كبير أو مو JSON', () => {
    assert.throws(() => parseRequest('x'.repeat(3000)));
    assert.throws(() => parseRequest('{oops'));
    assert.throws(() => parseRequest(''));
  });
});

describe('الدالة كاملة', () => {
  const env = { BUCKET: 'damani-images-test', AWS_REGION: 'eu-central-1', FIREBASE_PROJECT_ID: PROJECT };
  const creds = () => ({ accessKeyId: 'TESTKEY', secretAccessKey: 'testsecret', sessionToken: 'sess' });
  const h = makeHandler({ env, now: () => NOW, credentials: creds });
  const call = (body, tok = token(), method = 'POST') =>
    h({ requestContext: { http: { method } }, headers: tok == null ? {} : { authorization: `Bearer ${tok}` }, body: typeof body === 'string' ? body : JSON.stringify(body) });

  test('رفع: رابط لمجلد المستخدم نفسه بس، ويفرض الحجم والنوع وعدم الكتابة فوق ملف', async () => {
    const r = await call({ action: 'upload', name: '1733990000123.jpg', contentType: 'image/jpeg', size: 2048 });
    assert.equal(r.statusCode, 200);
    const b = JSON.parse(r.body);
    assert.equal(b.method, 'PUT');
    assert.ok(b.url.startsWith('https://damani-images-test.s3.eu-central-1.amazonaws.com/users/aliceUid123/images/1733990000123.jpg?'));
    assert.deepEqual(b.headers, { 'content-type': 'image/jpeg', 'content-length': '2048', 'if-none-match': '*' });
    assert.match(b.url, /X-Amz-SignedHeaders=content-length%3Bcontent-type%3Bhost%3Bif-none-match/);
    assert.match(b.url, /X-Amz-Expires=300/);
    assert.equal(r.headers['cache-control'], 'no-store');
    assert.ok(!r.body.includes('testsecret'));
  });

  test('تنزيل وحذف', async () => {
    assert.equal(JSON.parse((await call({ action: 'download', name: 'a.png' })).body).method, 'GET');
    assert.equal(JSON.parse((await call({ action: 'delete', name: 'a.png' })).body).method, 'DELETE');
  });

  test('بدون توكن أو بتوكن غلط: 401 قبل ما نقرا الطلب', async () => {
    assert.equal((await call({ action: 'download', name: 'a.png' }, null)).statusCode, 401);
    assert.equal((await call('{not json', 'garbage')).statusCode, 401);
    assert.equal((await call({ action: 'download', name: 'a.png' }, token({ aud: 'x' }))).statusCode, 401);
  });

  test('ما يقدر يوصل لمجلد غيره', async () => {
    const r = await call({ action: 'download', name: 'a.png', uid: 'bobUid' });
    assert.equal(r.statusCode, 400);
    const r2 = await call({ action: 'download', name: '../../bobUid/images/a.png' });
    assert.equal(r2.statusCode, 400);
  });

  test('GET ممنوع (POST بس)', async () => {
    assert.equal((await call({}, token(), 'GET')).statusCode, 405);
  });

  test('الرفع لإيميل متأكد منه بس، والتنزيل والحذف مسموحة', async () => {
    const unverified = token({ email_verified: false });
    const up = await call({ action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 10 }, unverified);
    assert.equal(up.statusCode, 403);
    assert.equal(JSON.parse(up.body).error, 'email_unverified');
    assert.ok(!up.body.includes('amazonaws'));
    const noClaim = token({ email_verified: undefined });
    assert.equal((await call({ action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 10 }, noClaim)).statusCode, 403);
    assert.equal((await call({ action: 'download', name: 'a.jpg' }, unverified)).statusCode, 200);
    assert.equal((await call({ action: 'delete', name: 'a.jpg' }, unverified)).statusCode, 200);
  });

  test('سقف يومي للرفع لكل مستخدم (حد للصرف)', async () => {
    let n = NOW;
    const hh = makeHandler({ env, now: () => n, credentials: creds });
    const up = (sub = 'aliceUid123') =>
      hh({ requestContext: { http: { method: 'POST' } }, headers: { authorization: `Bearer ${token({ sub })}` }, body: JSON.stringify({ action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 10 }) });
    for (let i = 0; i < LIMITS.uploadsPerDay; i++) {
      n = NOW + i * 1001; // أقل من 60 بالدقيقة
      assert.equal((await up()).statusCode, 200, `رفع ${i}`);
    }
    assert.equal((await up()).statusCode, 429);
    assert.equal((await up('bobUid')).statusCode, 200);
  });

  test('حد الطلبات لكل مستخدم', async () => {
    for (let i = 0; i < LIMITS.perMinute; i++) assert.equal((await call({ action: 'download', name: 'a.png' })).statusCode, 200);
    assert.equal((await call({ action: 'download', name: 'a.png' })).statusCode, 429);
    // مستخدم ثاني ما يتأثر
    assert.equal((await call({ action: 'download', name: 'a.png' }, token({ sub: 'bobUid' }))).statusCode, 200);
  });

  test('الطلبات المرفوضة تنحسب بعد: إيميل ما تأكد أو جسم غلط ما يقدر يغرق الدالة', async () => {
    const unverified = token({ sub: 'floodUid', email_verified: false });
    const up = { action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 10 };
    for (let i = 0; i < LIMITS.perMinute; i++) assert.equal((await call(up, unverified)).statusCode, 403);
    assert.equal((await call(up, unverified)).statusCode, 429);
    const bad = token({ sub: 'badUid' });
    for (let i = 0; i < LIMITS.perMinute; i++) assert.equal((await call('{oops', bad)).statusCode, 400);
    assert.equal((await call('{oops', bad)).statusCode, 429);
  });

  test('سقف الرفع ما ينحسب عليه اللي انرفض، والتنزيل يكمل بعد ما يخلص', async () => {
    let n = NOW;
    const hh = makeHandler({ env, now: () => n, credentials: creds });
    const go = (body, tok = token()) => hh({ requestContext: { http: { method: 'POST' } }, headers: { authorization: `Bearer ${tok}` }, body: JSON.stringify(body) });
    const up = { action: 'upload', name: 'a.jpg', contentType: 'image/jpeg', size: 10 };
    for (let i = 0; i < 5; i++) assert.equal((await go(up, token({ email_verified: false }))).statusCode, 403);
    n += 61_000; // دقيقة جديدة
    for (let i = 0; i < LIMITS.uploadsPerDay; i++) {
      n += 1001;
      assert.equal((await go(up)).statusCode, 200, `رفع ${i}`);
    }
    n += 61_000; // الحد بالدقيقة فاضي، واللي باقي سقف اليوم
    assert.equal((await go(up)).statusCode, 429);
    assert.equal((await go({ action: 'download', name: 'a.jpg' })).statusCode, 200);
    assert.equal((await go({ action: 'delete', name: 'a.jpg' })).statusCode, 200);
  });

  test('إعدادات ناقصة توقف الدالة', () => {
    assert.throws(() => makeHandler({ env: { AWS_REGION: 'x' } }));
  });

  test('السجلات ما فيها التوكن', async () => {
    const lines = [];
    const orig = console.log;
    console.log = (s) => lines.push(s);
    try {
      const tok = token();
      await call({ action: 'download', name: 'a.png' }, tok);
      await call({ action: 'download', name: 'a.png' }, 'bad.token.here');
      const all = lines.join('\n');
      assert.ok(!all.includes(tok.split('.')[2]));
      assert.ok(!all.includes('aliceUid123'));
    } finally {
      console.log = orig;
    }
  });
});
