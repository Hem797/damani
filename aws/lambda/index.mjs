// سيرفر صغير (AWS Lambda) لنسخة صور ضماني على S3.
//
// ليش سيرفر؟ مفاتيح AWS ما تنحط في التطبيق أبد (القاعدة 1). التطبيق يرسل توكن دخول Firebase،
// والسيرفر يتحقق منه ويعطيه رابط مؤقت (5 دقايق) لملف واحد في مجلده هو بس: users/{uid}/images/{name}.
//
// - التحقق من التوكن بمفاتيح Google العامة (RS256)، والمشروع والمُصدر ووقت الانتهاء، ودخول بالإيميل وكلمة المرور.
// - الطلب يتفحص بصرامة: حقول معروفة بس، اسم ملف بنمط ثابت، نوع صورة، وحجم ≤ 5 ميقا (القاعدة 8 و14).
// - رابط الرفع يفرض الحجم والنوع، وما يكتب فوق ملف موجود (If-None-Match: *).
// - الرفع لإيميل متأكد منه بس (email_verified): حساب بإيميل وهمي ما يقدر يعبي الحاوية ويكلّف (القاعدة 16).
// - حد للطلبات لكل مستخدم (القاعدة 15)، وسجلات بدون توكنات ولا معرّفات كاملة (القاعدة 19).
// - بدون مكتبات خارجية: node:crypto بس (القاعدة 17 و18).
import { createHash, createHmac, createVerify, X509Certificate } from 'node:crypto';

export const MAX_BYTES = 5 * 1024 * 1024;
export const URL_TTL = 300; // ثواني
export const NAME = /^[A-Za-z0-9_-]{1,80}\.[A-Za-z]{3,4}$/;
export const UID = /^[A-Za-z0-9_-]{1,128}$/;
export const TYPES = new Set(['image/jpeg', 'image/png', 'image/heic', 'image/heif', 'image/webp']);
const ACTIONS = new Set(['upload', 'download', 'delete']);
const MAX_BODY = 2048;
const CERTS_URL = 'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';

// ─────────────────────────────── التحقق من توكن Firebase ───────────────────────────────

let certCache = { keys: null, until: 0 };

async function googleCerts(now) {
  if (certCache.keys && now < certCache.until) return certCache.keys;
  const res = await fetch(CERTS_URL, { signal: AbortSignal.timeout(5000) });
  if (!res.ok) throw new Error(`certs ${res.status}`);
  const maxAge = Number(/max-age=(\d+)/.exec(res.headers.get('cache-control') ?? '')?.[1] ?? 3600);
  const keys = await res.json();
  certCache = { keys, until: now + Math.min(maxAge, 6 * 3600) * 1000 };
  return keys;
}

/** للاختبارات: مفاتيح ثابتة بدل اللي من Google. */
export function _setCerts(keys, until = Number.MAX_SAFE_INTEGER) {
  certCache = { keys, until };
}

const b64url = (s) => Buffer.from(s, 'base64url');

export class AuthError extends Error {}

/** يرجّع uid لو التوكن سليم، وإلا يرمي AuthError. */
export async function verifyFirebaseToken(token, projectId, now = Date.now()) {
  return (await verifyFirebaseClaims(token, projectId, now)).uid;
}

/** نفس [verifyFirebaseToken]، ومعه هل الإيميل متأكد منه. */
export async function verifyFirebaseClaims(token, projectId, now = Date.now()) {
  if (typeof token !== 'string' || token.length > 4096) throw new AuthError('format');
  const parts = token.split('.');
  if (parts.length !== 3) throw new AuthError('format');
  let header, payload;
  try {
    header = JSON.parse(b64url(parts[0]).toString('utf8'));
    payload = JSON.parse(b64url(parts[1]).toString('utf8'));
  } catch {
    throw new AuthError('format');
  }
  if (header.alg !== 'RS256' || typeof header.kid !== 'string') throw new AuthError('alg');
  const keys = await googleCerts(now);
  const pem = keys[header.kid];
  if (typeof pem !== 'string') throw new AuthError('kid');
  const key = new X509Certificate(pem).publicKey;
  const ok = createVerify('RSA-SHA256').update(`${parts[0]}.${parts[1]}`).verify(key, b64url(parts[2]));
  if (!ok) throw new AuthError('signature');

  const t = Math.floor(now / 1000);
  const skew = 60;
  if (payload.aud !== projectId) throw new AuthError('aud');
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) throw new AuthError('iss');
  if (typeof payload.exp !== 'number' || payload.exp <= t - skew) throw new AuthError('exp');
  if (typeof payload.iat !== 'number' || payload.iat > t + skew) throw new AuthError('iat');
  if (typeof payload.auth_time !== 'number' || payload.auth_time > t + skew) throw new AuthError('auth_time');
  if (typeof payload.sub !== 'string' || !UID.test(payload.sub)) throw new AuthError('sub');
  if (payload.firebase?.sign_in_provider !== 'password') throw new AuthError('provider');
  return { uid: payload.sub, emailVerified: payload.email_verified === true };
}

// ─────────────────────────────── روابط S3 المؤقتة (SigV4) ───────────────────────────────

const sha256 = (s) => createHash('sha256').update(s).digest('hex');
const hmac = (k, s) => createHmac('sha256', k).update(s).digest();
const enc = (s) => encodeURIComponent(s).replace(/[!'()*]/g, (c) => '%' + c.charCodeAt(0).toString(16).toUpperCase());

/**
 * رابط موقّع (query string) لطلب واحد على S3. headers: هيدرات لازم يرسلها التطبيق نفسها (تدخل في التوقيع).
 * creds: { accessKeyId, secretAccessKey, sessionToken? } — في Lambda تجي من صلاحية الدالة نفسها.
 */
export function presign({ method, bucket, region, key, headers = {}, expires = URL_TTL, creds, date = new Date(), host = `${bucket}.s3.${region}.amazonaws.com` }) {
  const amzDate = date.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
  const day = amzDate.slice(0, 8);
  const scope = `${day}/${region}/s3/aws4_request`;
  const allHeaders = { host, ...Object.fromEntries(Object.entries(headers).map(([k, v]) => [k.toLowerCase(), String(v).trim()])) };
  const names = Object.keys(allHeaders).sort();
  const signedHeaders = names.join(';');
  const query = {
    'X-Amz-Algorithm': 'AWS4-HMAC-SHA256',
    'X-Amz-Credential': `${creds.accessKeyId}/${scope}`,
    'X-Amz-Date': amzDate,
    'X-Amz-Expires': String(expires),
    'X-Amz-SignedHeaders': signedHeaders,
  };
  if (creds.sessionToken) query['X-Amz-Security-Token'] = creds.sessionToken;
  const canonicalQuery = Object.keys(query)
    .sort()
    .map((k) => `${enc(k)}=${enc(query[k])}`)
    .join('&');
  const path = '/' + key.split('/').map(enc).join('/');
  const canonical = [method, path, canonicalQuery, names.map((n) => `${n}:${allHeaders[n]}\n`).join(''), signedHeaders, 'UNSIGNED-PAYLOAD'].join('\n');
  const toSign = ['AWS4-HMAC-SHA256', amzDate, scope, sha256(canonical)].join('\n');
  const kDate = hmac(`AWS4${creds.secretAccessKey}`, day);
  const kSigning = hmac(hmac(hmac(kDate, region), 's3'), 'aws4_request');
  const signature = createHmac('sha256', kSigning).update(toSign).digest('hex');
  return `https://${host}${path}?${canonicalQuery}&X-Amz-Signature=${signature}`;
}

// ─────────────────────────────── حد الطلبات ───────────────────────────────

// لكل نسخة من الدالة (best-effort). السقف الحقيقي للصرف: ReservedConcurrentExecutions في القالب + تنبيه الميزانية.
const hits = new Map();
// uploadsPerDay = نفس سقف التطبيق (Limits.imageUploads): 300 × 5 ميقا = 1.5 قيقا باليوم كحد أقصى لكل حساب.
export const LIMITS = { perMinute: 60, perDay: 1500, uploadsPerDay: 300 };

function windowOf(uid, now) {
  const h = hits.get(uid) ?? { minute: [], day: [], uploads: [] };
  h.minute = h.minute.filter((t) => now - t < 60_000);
  h.day = h.day.filter((t) => now - t < 86_400_000);
  h.uploads = h.uploads.filter((t) => now - t < 86_400_000);
  hits.set(uid, h);
  if (hits.size > 5000) hits.delete(hits.keys().next().value);
  return h;
}

/** حد كل الطلبات (بالدقيقة واليوم). يسجّل الطلب لو مسموح. */
export function rateLimited(uid, now = Date.now()) {
  const h = windowOf(uid, now);
  if (h.minute.length >= LIMITS.perMinute || h.day.length >= LIMITS.perDay) return true;
  h.minute.push(now);
  h.day.push(now);
  return false;
}

/** سقف الرفع باليوم (فوق الحد العام). */
export function uploadLimited(uid, now = Date.now()) {
  const h = windowOf(uid, now);
  if (h.uploads.length >= LIMITS.uploadsPerDay) return true;
  h.uploads.push(now);
  return false;
}

export function _resetLimits() {
  hits.clear();
}

// ─────────────────────────────── الطلب ───────────────────────────────

export class BadRequest extends Error {}

/** يتحقق من جسم الطلب: حقول معروفة بس، والقيم بأنواعها وحدودها. */
export function parseRequest(raw) {
  if (typeof raw !== 'string' || raw.length === 0 || raw.length > MAX_BODY) throw new BadRequest('size');
  let b;
  try {
    b = JSON.parse(raw);
  } catch {
    throw new BadRequest('json');
  }
  if (!b || typeof b !== 'object' || Array.isArray(b)) throw new BadRequest('shape');
  const allowed = b.action === 'upload' ? ['action', 'name', 'contentType', 'size'] : ['action', 'name'];
  if (!ACTIONS.has(b.action)) throw new BadRequest('action');
  for (const k of Object.keys(b)) if (!allowed.includes(k)) throw new BadRequest('field');
  if (typeof b.name !== 'string' || !NAME.test(b.name)) throw new BadRequest('name');
  if (b.action === 'upload') {
    if (!TYPES.has(b.contentType)) throw new BadRequest('type');
    if (!Number.isInteger(b.size) || b.size <= 0 || b.size > MAX_BYTES) throw new BadRequest('size');
  }
  return b;
}

const json = (statusCode, body) => ({
  statusCode,
  headers: { 'content-type': 'application/json', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff' },
  body: JSON.stringify(body),
});

const log = (fields) => console.log(JSON.stringify({ at: new Date().toISOString(), ...fields }));
const short = (uid) => sha256(uid).slice(0, 10); // ما نسجّل المعرّف كامل

export function makeHandler({ env = process.env, now = () => Date.now(), credentials } = {}) {
  const bucket = env.BUCKET;
  const region = env.AWS_REGION;
  const projectId = env.FIREBASE_PROJECT_ID;
  // القاعدة 2: الإعدادات الناقصة توقف الدالة
  if (!bucket || !region || !projectId) throw new Error('missing BUCKET / AWS_REGION / FIREBASE_PROJECT_ID');
  const creds = credentials ?? (() => ({ accessKeyId: env.AWS_ACCESS_KEY_ID, secretAccessKey: env.AWS_SECRET_ACCESS_KEY, sessionToken: env.AWS_SESSION_TOKEN }));

  return async (event) => {
    const method = event?.requestContext?.http?.method;
    if (method !== 'POST') return json(405, { error: 'method' });
    // الصلاحية أول، قبل ما نقرا جسم الطلب (القاعدة 7)
    const auth = event.headers?.authorization ?? event.headers?.Authorization ?? '';
    const token = /^Bearer (.+)$/.exec(auth)?.[1];
    let uid, emailVerified;
    try {
      ({ uid, emailVerified } = await verifyFirebaseClaims(token, projectId, now()));
    } catch (e) {
      log({ level: 'warn', msg: 'auth_rejected', reason: e instanceof AuthError ? e.message : 'error' });
      return json(401, { error: 'unauthorized' });
    }
    // كل طلب ينحسب أول ما نعرف صاحبه، حتى اللي بينرفض بعدين (جسم غلط أو إيميل ما تأكد) — وإلا يقدر يغرق الدالة ويكلّف
    const limited = () => {
      log({ level: 'warn', msg: 'rate_limited', user: short(uid) });
      return json(429, { error: 'rate_limited' });
    };
    if (rateLimited(uid, now())) return limited();
    let req;
    try {
      const raw = event.isBase64Encoded ? Buffer.from(event.body ?? '', 'base64').toString('utf8') : event.body;
      req = parseRequest(raw);
    } catch (e) {
      log({ level: 'warn', msg: 'bad_request', reason: e instanceof BadRequest ? e.message : 'error', user: short(uid) });
      return json(400, { error: 'bad_request' });
    }
    // الرفع يكلّف: لإيميل متأكد منه بس (التنزيل والحذف مسموحة عشان صاحب الحساب يرجّع أو يمسح صوره)
    if (req.action === 'upload' && !emailVerified) {
      log({ level: 'warn', msg: 'email_unverified', user: short(uid) });
      return json(403, { error: 'email_unverified' });
    }
    if (req.action === 'upload' && uploadLimited(uid, now())) return limited();
    const key = `users/${uid}/images/${req.name}`;
    const c = creds();
    const date = new Date(now());
    let out;
    if (req.action === 'upload') {
      const headers = { 'content-type': req.contentType, 'content-length': String(req.size), 'if-none-match': '*' };
      out = { method: 'PUT', url: presign({ method: 'PUT', bucket, region, key, headers, creds: c, date }), headers };
    } else if (req.action === 'download') {
      out = { method: 'GET', url: presign({ method: 'GET', bucket, region, key, creds: c, date }), headers: {} };
    } else {
      out = { method: 'DELETE', url: presign({ method: 'DELETE', bucket, region, key, creds: c, date }), headers: {} };
    }
    log({ level: 'info', msg: 'presigned', action: req.action, user: short(uid) });
    return json(200, { ...out, expiresIn: URL_TTL });
  };
}

let cached;
export const handler = (event) => (cached ??= makeHandler())(event);
