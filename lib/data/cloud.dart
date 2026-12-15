import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_config.dart';
import 'image_backup.dart';
import 'premium.dart';
import 'rate_limit.dart';
import 'store.dart';
import 'text_clean.dart';

/// نتيجة الحفظ: [synced] السيرفر أكّد إنه وصل، [pending] انحفظ على الجوال وبيرتفع أول ما يرجع النت،
/// [local] على الجوال بس (بدون حساب أو بيانات تجريبية).
enum SaveResult { synced, pending, local }

/// الحساب والحفظ السحابي (Firebase): تسجيل بالإيميل، ومزامنة الفواتير وطلبات الضمان.
///
/// البيانات محفوظة في `users/{uid}/products` و `users/{uid}/claims`،
/// وقواعد Firestore تمنع أي أحد غير صاحب الحساب من قراءتها أو تعديلها.
/// الصور تبقى على الجوال (وتنحفظ في ملف النسخة الاحتياطية).
class Cloud extends ChangeNotifier {
  Cloud._();
  static final instance = Cloud._();

  FirebaseAuth? _auth;
  FirebaseFirestore? _db;
  StreamSubscription<User?>? _authSub;
  Timer? _debounce;
  Timer? _retry;
  int _failures = 0;
  Future<bool> _chain = Future.value(true);

  /// أقصى انتظار لرد السيرفر قبل ما نعتبر النت مقطوع (الكتابة تبقى في الطابور وتكمل لحالها لو رجع).
  static const serverTimeout = Duration(seconds: 12);

  /// انتظار متزايد بين المحاولات لما يفشل الرفع (ما نغرق السيرفر لو النت مقطوع أو فيه ضغط).
  static const retryDelays = [Duration(seconds: 5), Duration(seconds: 15), Duration(seconds: 30), Duration(minutes: 1), Duration(minutes: 2), Duration(minutes: 5)];

  /// آخر نسخة وصلت للسحابة (رقم العنصر ← محتواه) عشان نرفع اللي تغيّر بس.
  Map<String, String> _sentProducts = {};
  Map<String, String> _sentClaims = {};
  Map<String, String> _sentExpenses = {};
  String? _sentName;

  bool syncing = false;
  DateTime? lastSync;
  String? lastError;

  // ─── نسخة الصور (الميزة 2) ───
  ImageStorage? _images;

  /// أسماء الصور الموجودة في السحابة (رفعها هذا الجوال أو استرجعها).
  Set<String> _uploaded = {};

  /// اسم الصورة في السحابة لكل فاتورة: 'p:{id}:invoice' أو 'p:{id}:warranty' ← الاسم.
  final Map<String, String> _refs = {};

  /// أسماء صور كل طلب صيانة في السحابة.
  final Map<String, List<String>> _claimRefs = {};

  /// صور موجودة في السحابة وتنتظر تنزل على هذا الجوال (جوال جديد).
  final Set<String> _restoring = {};
  String? _imageStateUid;
  bool _imagesBusy = false;
  bool _pulledOnce = false;
  Timer? _imageRetry;
  int _imageFailures = 0;

  /// كم صورة على الجوال ما ارتفعت للحين.
  int imagesPending = 0;

  /// خدمة الصور مو مفعّلة في Firebase (أو القواعد ما انرفعت) — الصور تبقى على الجوال.
  bool imagesUnavailable = false;
  String? imagesError;

  /// نسخة الصور شغّالة؟ (سيرفر صور S3 مربوط + الميزة متاحة للمستخدم)
  bool get imagesEnabled => _images != null && Premium.canUse(Feature.cloudBackup);

  /// كم صورة محفوظة في حسابك.
  int get imagesBackedUp => {..._refs.values, for (final l in _claimRefs.values) ...l}.length;

  /// هل Firebase مربوط بالتطبيق؟ (إذا لا، التطبيق يشتغل على الجوال فقط)
  bool get enabled => _auth != null;
  User? get user => _auth?.currentUser;
  bool get signedIn => user != null;

  /// الإيميل متأكد منه؟ (ضغط الرابط اللي وصله عند التسجيل). نسخة الصور تنتظره:
  /// سيرفر الصور يرفض الرفع بدونه، عشان حساب بإيميل وهمي ما يعبي التخزين ويكلّف.
  bool get emailVerified => user?.emailVerified ?? false;

  /// يتأكد من السيرفر لو المستخدم ضغط رابط التأكيد، ويجدد التوكن عشان يحمل التأكيد.
  Future<bool> checkVerified() async {
    final u = user;
    if (u == null) return false;
    if (!u.emailVerified) {
      await retryNetwork(() => u.reload());
      if (user?.emailVerified ?? false) await user?.getIdToken(true);
    }
    notifyListeners();
    if (emailVerified) unawaited(syncImages());
    return emailVerified;
  }

  /// يرسل رابط التأكيد مرة ثانية (بحد: 3 بالساعة).
  Future<void> resendVerification() async {
    final u = user;
    if (u == null || u.emailVerified) return;
    Limits.verifyEmail.hit();
    await retryNetwork(() => u.sendEmailVerification());
  }

  Future<void> init() async {
    final options = FirebaseConfig.options;
    if (options == null) return;
    try {
      await Firebase.initializeApp(options: options);
      // بدون نسخة Firestore على قرص الجوال: التطبيق عنده نسخته (store)، وكذا ما يبقى شي بعد الخروج.
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
      attach(FirebaseAuth.instance, FirebaseFirestore.instance, images: ImageFiles.cloudEnabled ? S3ImageStorage(endpoint: Uri.parse(S3Config.endpoint), idToken: () async => FirebaseAuth.instance.currentUser?.getIdToken()) : null);
    } catch (e) {
      debugPrint('Cloud.init failed: ${e.runtimeType}');
    }
  }

  /// يربط الخدمات (منفصلة عشان الاختبارات تمرر نسخ وهمية).
  @visibleForTesting
  void attach(FirebaseAuth auth, FirebaseFirestore db, {ImageStorage? images}) {
    _auth = auth;
    _db = db;
    _images = images;
    _clearImageState();
    store.removeListener(_onStoreChange);
    store.addListener(_onStoreChange);
    _authSub?.cancel();
    _authSub = auth.authStateChanges().listen((_) => notifyListeners());
    if (signedIn) unawaited(pull());
  }

  // ─────────────────────────────── الحساب ───────────────────────────────

  Future<void> signIn(String email, String password) async {
    final auth = _need();
    Limits.signIn.hit();
    await retryNetwork(() => auth.signInWithEmailAndPassword(email: email.trim(), password: password));
    Limits.signIn.reset(); // دخل صح: نصفّر العداد
    await _afterSignIn();
  }

  Future<void> signUp(String name, String email, String password) async {
    final auth = _need();
    Limits.signUp.hit();
    UserCredential cred;
    try {
      cred = await retryNetwork(() => auth.createUserWithEmailAndPassword(email: email.trim(), password: password));
    } on FirebaseAuthException catch (e) {
      // النت انقطع بعد ما انشأ الحساب وقبل ما يوصلنا الرد: المحاولة الثانية تقول «مسجّل»، فنجرب ندخل بنفس البيانات.
      if (e.code != 'email-already-in-use' || !_retriedSignUp) rethrow;
      cred = await retryNetwork(() => auth.signInWithEmailAndPassword(email: email.trim(), password: password));
    }
    try {
      await cred.user?.updateDisplayName(cleanText(name, max: TextLimits.name));
      await cred.user?.sendEmailVerification();
    } catch (_) {}
    await _afterSignIn(name: name);
  }

  bool _retriedSignUp = false;

  Future<void> resetPassword(String email) async {
    final auth = _need();
    Limits.resetPassword.hit();
    await retryNetwork(() => auth.sendPasswordResetEmail(email: email.trim()));
  }

  /// النت ينقطع بنص الطلب: نعيد المحاولة (بانتظار متزايد) قبل ما نقول للمستخدم، وما ننتظر للأبد.
  Future<T> retryNetwork<T>(Future<T> Function() run, {int tries = 3, Duration timeout = const Duration(seconds: 20)}) async {
    _retriedSignUp = false;
    for (var i = 1;; i++) {
      try {
        return await run().timeout(timeout);
      } on TimeoutException {
        if (i >= tries) throw FirebaseAuthException(code: 'network-request-failed');
      } on FirebaseAuthException catch (e) {
        if (e.code != 'network-request-failed' || i >= tries) rethrow;
      }
      _retriedSignUp = true;
      await Future<void>.delayed(Duration(milliseconds: 600 * i));
    }
  }

  Future<void> signOut() async {
    await flush();
    _retry?.cancel();
    _failures = 0;
    _clearImageState();
    await _auth?.signOut();
    _sentProducts = {};
    _sentClaims = {};
    _sentExpenses = {};
    _sentName = null;
    lastSync = null;
    notifyListeners();
  }

  /// يحذف الحساب وكل بياناته من السحابة (يطلب كلمة المرور للتأكيد).
  Future<void> deleteAccount(String password) async {
    final u = user;
    if (u == null) return;
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email ?? '', password: password));
    final doc = _db!.collection('users').doc(u.uid);
    final images = <String>{..._uploaded, ..._refs.values, for (final l in _claimRefs.values) ...l};
    for (final name in const ['products', 'claims', 'expenses']) {
      final snap = await doc.collection(name).get();
      for (final d in snap.docs) {
        images.addAll(_refsIn(d.data()));
      }
      await _commit([for (final d in snap.docs) (b) => b.delete(d.reference)]);
    }
    // صور الحساب في Storage تنحذف بعد (لو وحدة فشلت نكمل: ما نخلي الحذف يوقف)
    for (final name in images) {
      try {
        await _images?.delete(_imagePath(u.uid, name));
      } catch (e) {
        debugPrint('Cloud.deleteAccount image failed: ${e.runtimeType}');
      }
    }
    await (await SharedPreferences.getInstance()).remove(_imageStateKey(u.uid));
    _clearImageState();
    await doc.delete();
    await u.delete();
    await _auth?.signOut();
    _sentProducts = {};
    _sentClaims = {};
    _sentExpenses = {};
    _sentName = null;
    notifyListeners();
  }

  FirebaseAuth _need() {
    final a = _auth;
    if (a == null) throw StateError('Firebase غير مربوط');
    return a;
  }

  Future<void> _afterSignIn({String? name}) async {
    final u = user!;
    // البيانات اللي على الجوال لحساب ثاني (مثلًا الجلسة انتهت بدون «تسجيل خروج»): ما تندمج في هذا الحساب.
    if (store.ownerUid != null && store.ownerUid != u.uid) {
      await store.wipeDevice();
      _sentProducts = {};
      _sentClaims = {};
      _sentExpenses = {};
      _sentName = null;
      _clearImageState();
    }
    store.setOwner(u.uid);
    store.login(email: u.email ?? '', name: name ?? u.displayName);
    await pull();
  }

  // ─────────────────────────────── المزامنة ───────────────────────────────

  DocumentReference<Map<String, dynamic>> get _me => _db!.collection('users').doc(user!.uid);

  /// يجيب بيانات الحساب ويدمجها مع اللي على الجوال، ويرفع الناقص.
  Future<void> pull() async {
    if (!signedIn) return;
    _set(syncing: true);
    try {
      // التوكن (JWT) عمره ساعة ويتجدد لحاله؛ هنا نجدده من السيرفر غصب عشان نعرف لو الحساب انحذف أو انوقف.
      if (!await _sessionValid()) return;
      await _loadImageState();
      final results = await Future.wait([_me.get(), _me.collection('products').get(), _me.collection('claims').get(), _me.collection('expenses').get()]);
      final profile = (results[0] as DocumentSnapshot<Map<String, dynamic>>).data();
      // اللي يجي من السحابة ما نثق فيه كمسارات ملفات: الحقول هذي تنشال لو موجودة
      final remoteP = {for (final d in (results[1] as QuerySnapshot<Map<String, dynamic>>).docs) if (validId(d.id)) d.id: _cleanRefs(toCloud(d.data()))};
      final remoteC = {for (final d in (results[2] as QuerySnapshot<Map<String, dynamic>>).docs) if (validId(d.id)) d.id: _cleanRefs(toCloud(d.data()))};
      final remoteE = {
        for (final d in (results[3] as QuerySnapshot<Map<String, dynamic>>).docs)
          if (validId(d.id) && _expenseOk(d.data())) d.id: toCloud(d.data()),
      };

      final remoteName = profile?['name'];
      if (remoteName is String && remoteName.isNotEmpty) store.setName(remoteName);

      if (store.isDemo) {
        // البيانات التجريبية ما ترتفع للسحابة: إذا الحساب فيه بيانات نعرضها بدالها
        if (remoteP.isNotEmpty || remoteC.isNotEmpty || remoteE.isNotEmpty) {
          _rememberRemoteImages(remoteP, remoteC, const {}, const {});
          store.replaceAll(remoteP.values, remoteC.values, remoteE.values);
        }
        _sentProducts = _snapshot(store.backupData()['products'] as List);
        _sentClaims = _snapshot(store.backupData()['claims'] as List);
        _sentExpenses = _snapshot(store.backupData()['expenses'] as List);
        _sentName = store.userName;
      } else {
        // دمج: اللي في السحابة يغلب عند التشابه، واللي على الجوال بس يرتفع.
        // مسارات الصور ما تنحفظ في السحابة (مكانها على هذا الجوال بس)، فنرجّعها من النسخة اللي على الجوال.
        final local = store.backupData();
        final localP = {for (final j in local['products'] as List) (j as Map)['id'] as String: j.cast<String, dynamic>()};
        final localC = {for (final j in local['claims'] as List) (j as Map)['id'] as String: j.cast<String, dynamic>()};
        final localE = {for (final j in local['expenses'] as List) (j as Map)['id'] as String: j.cast<String, dynamic>()};
        Map<String, dynamic> withPaths(Map<String, dynamic> remote, Map<String, dynamic>? mine, List<String> keys) =>
            {...remote, for (final k in keys) k: mine?[k]};
        final mergedP = {
          ...localP,
          for (final e in remoteP.entries) e.key: withPaths(e.value, localP[e.key], const ['invoiceImage', 'warrantyImage']),
        };
        final mergedC = {
          ...localC,
          for (final e in remoteC.entries) e.key: {...e.value, 'images': localC[e.key]?['images'] ?? const []},
        };
        _sentProducts = {for (final e in remoteP.entries) e.key: _enc(e.value)};
        _sentClaims = {for (final e in remoteC.entries) e.key: _enc(e.value)};
        _sentExpenses = {for (final e in remoteE.entries) e.key: _enc(e.value)};
        _sentName = remoteName is String ? remoteName : null;
        _rememberRemoteImages(remoteP, remoteC, localP, localC);
        store.replaceAll(mergedP.values, mergedC.values, {...localE, ...remoteE}.values);
        await _pushOnce();
      }
      lastSync = DateTime.now();
      lastError = null;
      _pulledOnce = true;
      unawaited(_restoreImages());
    } catch (e) {
      lastError = '$e';
      debugPrint('Cloud.pull failed: ${e.runtimeType}');
    } finally {
      _set(syncing: false);
    }
  }

  /// الجلسة صالحة؟ يجدد التوكن من السيرفر؛ لو الحساب انحذف أو انوقف من مكان ثاني نطلّعه.
  Future<bool> _sessionValid() async {
    try {
      await user?.getIdToken(true);
      return true;
    } on FirebaseAuthException catch (e) {
      if (const {'user-disabled', 'user-not-found', 'user-token-expired', 'invalid-user-token'}.contains(e.code)) {
        lastError = e.code;
        _debounce?.cancel();
        _retry?.cancel();
        await _auth?.signOut(); // بدون رفع: السيرفر بيرفض أصلًا
        notifyListeners();
        return false;
      }
      rethrow;
    }
  }

  void _onStoreChange() {
    if (!signedIn || syncing) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), () => unawaited(_push()));
  }

  /// يرفع أي تعديل ما ارتفع للحين (يُستدعى قبل الخروج).
  Future<void> flush() async {
    if ((_debounce?.isActive ?? false) || pending) {
      _debounce?.cancel();
      await _push();
    }
  }

  /// فيه تعديلات على الجوال ما أكّدها السيرفر للحين؟
  bool get pending {
    if (!signedIn || store.isDemo) return false;
    final data = store.backupData();
    return !mapEquals(_snapshot(data['products'] as List), _sentProducts) ||
        !mapEquals(_snapshot(data['claims'] as List), _sentClaims) ||
        !mapEquals(_snapshot(data['expenses'] as List), _sentExpenses) ||
        (_sentName != store.userName);
  }

  /// حالة فاتورة وحدة: السيرفر أكّدها، أو تنتظر النت، أو على الجوال بس.
  SaveResult statusOf(String productId) {
    if (!signedIn || store.isDemo) return SaveResult.local;
    final p = store.byId(productId);
    if (p == null) return SaveResult.local;
    final now = _snapshot([p.toJson()])[productId];
    return now != null && _sentProducts[productId] == now ? SaveResult.synced : SaveResult.pending;
  }

  /// يرفع الحين وينتظر تأكيد السيرفر — نستخدمه قبل ما نقول للمستخدم «تم».
  /// البيانات انحفظت على الجوال قبلها، فلو النت مقطوع ما يضيع شي: ترتفع لحالها لما يرجع.
  Future<SaveResult> saveNow() async {
    if (!signedIn || store.isDemo) return SaveResult.local;
    _debounce?.cancel();
    final ok = await _push();
    return ok && !pending ? SaveResult.synced : SaveResult.pending;
  }

  /// محاولة رفع وحدة بالمرة (بالترتيب)، عشان ما ترتفع نفس البيانات مرتين بنفس الوقت.
  Future<bool> _push() => _chain = _chain.then((_) => _pushOnce(), onError: (_) => _pushOnce());

  void _scheduleRetry() {
    _retry?.cancel();
    final delay = retryDelays[_failures.clamp(0, retryDelays.length - 1)];
    _failures++;
    _retry = Timer(delay, () {
      if (signedIn && pending) unawaited(_push());
    });
  }

  Future<bool> _pushOnce() async {
    if (!signedIn) return false;
    if (store.isDemo) return true; // ما نرفع البيانات التجريبية
    final data = store.backupData();
    final nowP = _snapshot(data['products'] as List);
    final nowC = _snapshot(data['claims'] as List);
    final nowE = _snapshot(data['expenses'] as List);
    final ops = <void Function(WriteBatch)>[];
    void diff(String col, Map<String, String> sent, Map<String, String> now) {
      for (final e in now.entries) {
        // updatedAt من ساعة السيرفر: القواعد تستخدمه كحد للكتابة على نفس المستند (ضد الإغراق)
        if (sent[e.key] != e.value) ops.add((b) => b.set(_me.collection(col).doc(e.key), {...jsonDecode(e.value) as Map<String, dynamic>, 'updatedAt': FieldValue.serverTimestamp()}));
      }
      for (final id in sent.keys) {
        if (!now.containsKey(id)) ops.add((b) => b.delete(_me.collection(col).doc(id)));
      }
    }

    diff('products', _sentProducts, nowP);
    diff('claims', _sentClaims, nowC);
    diff('expenses', _sentExpenses, nowE);
    if (_sentName != store.userName) {
      final name = store.userName;
      ops.add((b) => b.set(_me, {'name': name, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));
    }
    if (ops.isEmpty) {
      unawaited(syncImages());
      return true;
    }
    try {
      await _commit(ops).timeout(serverTimeout);
      _sentProducts = nowP;
      _sentClaims = nowC;
      _sentExpenses = nowE;
      _sentName = store.userName;
      lastSync = DateTime.now();
      lastError = null;
      _failures = 0;
      _retry?.cancel();
      notifyListeners();
      unawaited(syncImages());
      return true;
    } catch (e) {
      lastError = e is TimeoutException ? 'timeout' : '$e';
      debugPrint('Cloud.push failed: ${e.runtimeType}');
      _scheduleRetry();
      notifyListeners();
      return false;
    }
  }

  /// لما يرجع المستخدم للتطبيق: نرفع اللي ما ارتفع (لو النت رجع وهو برا).
  void onResume() {
    if (signedIn && pending) {
      _failures = 0;
      unawaited(_push());
    }
    // رجع من الإيميل بعد ما ضغط رابط التأكيد؟
    if (signedIn && !emailVerified) unawaited(checkVerified().then((_) {}, onError: (_) {}));
    if (signedIn && (imagesPending > 0 || _restoring.isNotEmpty)) {
      _imageFailures = 0;
      unawaited(syncImages());
      unawaited(_restoreImages());
    }
  }

  // ─────────────────────────────── نسخة الصور ───────────────────────────────

  static String _imagePath(String uid, String name) => 'users/$uid/images/$name';
  static String _imageStateKey(String uid) => 'imageBackup.$uid';

  void _clearImageState() {
    _uploaded = {};
    _refs.clear();
    _claimRefs.clear();
    _restoring.clear();
    _imageStateUid = null;
    _pulledOnce = false;
    _imageRetry?.cancel();
    _imageFailures = 0;
    imagesPending = 0;
    imagesUnavailable = false;
    imagesError = null;
  }

  /// حالة الصور محفوظة على الجوال لكل حساب (وش ارتفع، ووين) عشان ما نرفع نفس الصورة مرتين.
  Future<void> _loadImageState() async {
    final uid = user?.uid;
    if (uid == null || _imageStateUid == uid) return;
    _clearImageState();
    _imageStateUid = uid;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_imageStateKey(uid));
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _uploaded = {for (final n in (j['uploaded'] as List? ?? const [])) if (n is String && ImageFiles.validName.hasMatch(n)) n};
      for (final e in ((j['refs'] as Map?) ?? const {}).entries) {
        if (e.value is String && ImageFiles.validName.hasMatch(e.value as String)) _refs['${e.key}'] = e.value as String;
      }
      for (final e in ((j['claimRefs'] as Map?) ?? const {}).entries) {
        if (e.value is List) _claimRefs['${e.key}'] = [for (final n in e.value as List) if (n is String && ImageFiles.validName.hasMatch(n)) n];
      }
    } catch (e) {
      debugPrint('Cloud.loadImageState failed: ${e.runtimeType}');
    }
  }

  Future<void> _saveImageState() async {
    final uid = _imageStateUid;
    if (uid == null) return;
    await (await SharedPreferences.getInstance()).setString(_imageStateKey(uid), jsonEncode({'uploaded': _uploaded.toList(), 'refs': _refs, 'claimRefs': _claimRefs}));
  }

  /// أسماء الصور في مستند من السحابة.
  static Iterable<String> _refsIn(Map<String, dynamic> d) sync* {
    for (final k in const ['invoiceImageRef', 'warrantyImageRef']) {
      final v = d[k];
      if (v is String && ImageFiles.validName.hasMatch(v)) yield v;
    }
    final l = d['imageRefs'];
    if (l is List) {
      for (final v in l) {
        if (v is String && ImageFiles.validName.hasMatch(v)) yield v;
      }
    }
  }

  /// اللي يجي من السحابة ما نثق فيه: أسماء الصور لازم تطابق النمط، وإلا تنشال.
  static Map<String, dynamic> _cleanRefs(Map<String, dynamic> d) {
    final out = Map<String, dynamic>.of(d);
    for (final k in const ['invoiceImageRef', 'warrantyImageRef']) {
      if (out[k] is! String || !ImageFiles.validName.hasMatch(out[k] as String)) out.remove(k);
    }
    if (out.containsKey('imageRefs')) {
      final l = [for (final v in (out['imageRefs'] is List ? out['imageRefs'] as List : const [])) if (v is String && ImageFiles.validName.hasMatch(v)) v];
      if (l.isEmpty) {
        out.remove('imageRefs');
      } else {
        out['imageRefs'] = l.take(10).toList();
      }
    }
    return out;
  }

  /// يسجّل صور السحابة؛ اللي ما لها ملف على هذا الجوال تنتظر تنزل.
  void _rememberRemoteImages(Map<String, Map<String, dynamic>> remoteP, Map<String, Map<String, dynamic>> remoteC, Map<String, Map<String, dynamic>> localP, Map<String, Map<String, dynamic>> localC) {
    for (final e in remoteP.entries) {
      for (final (kind, refKey, pathKey) in const [('invoice', 'invoiceImageRef', 'invoiceImage'), ('warranty', 'warrantyImageRef', 'warrantyImage')]) {
        final ref = e.value[refKey];
        if (ref is! String) continue;
        final key = 'p:${e.key}:$kind';
        _refs[key] = ref;
        _uploaded.add(ref);
        final local = localP[e.key]?[pathKey];
        if (local is! String || !_fileExists(local)) _restoring.add(key);
      }
    }
    for (final e in remoteC.entries) {
      final refs = e.value['imageRefs'];
      if (refs is! List || refs.isEmpty) continue;
      _claimRefs[e.key] = refs.cast<String>();
      _uploaded.addAll(refs.cast<String>());
      final local = localC[e.key]?['images'];
      if (local is! List || local.isEmpty) _restoring.add('c:${e.key}');
    }
  }

  static bool _fileExists(String path) {
    try {
      return !kIsWeb && File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// يضيف أسماء الصور (اللي في السحابة) لنسخة المستند.
  Map<String, dynamic> _withImageRefs(Map<String, dynamic> local, Map<String, dynamic> cloud) {
    if (local.containsKey('amount')) return cloud; // المصاريف ما لها صور
    final id = local['id'] as String;
    if (local.containsKey('price')) {
      for (final (kind, refKey, pathKey) in const [('invoice', 'invoiceImageRef', 'invoiceImage'), ('warranty', 'warrantyImageRef', 'warrantyImage')]) {
        final ref = _refFor('p:$id:$kind', local[pathKey] as String?);
        if (ref != null) cloud[refKey] = ref;
      }
    } else {
      final refs = _claimRefsFor(id, [for (final p in (local['images'] as List? ?? const [])) if (p is String) p]);
      if (refs.isNotEmpty) cloud['imageRefs'] = refs;
    }
    return cloud;
  }

  String? _refFor(String key, String? localPath) {
    final name = ImageFiles.nameOf(localPath);
    if (name != null && _uploaded.contains(name)) return _refs[key] = name;
    if (name == null && !_restoring.contains(key)) {
      _refs.remove(key);
      return null;
    }
    return _refs[key]; // الصورة الجديدة ما ارتفعت للحين، أو القديمة تنتظر تنزل: نخلي اللي في السحابة
  }

  List<String> _claimRefsFor(String id, List<String> paths) {
    final names = [for (final p in paths) ImageFiles.nameOf(p)].whereType<String>().toList();
    if (names.isEmpty) {
      if (_restoring.contains('c:$id')) return _claimRefs[id] ?? const [];
      _claimRefs.remove(id);
      return const [];
    }
    final up = names.where(_uploaded.contains).take(10).toList();
    if (up.isEmpty) return _claimRefs[id] ?? const [];
    return _claimRefs[id] = up;
  }

  /// يرفع الصور اللي ما ارتفعت، ويحذف من السحابة الصور اللي ما عادت مستخدمة.
  /// يشتغل بعد كل حفظ ناجح، وما يأخر «تم» (البيانات أول، والصور وراها).
  Future<void> syncImages() async {
    // الرفع لإيميل متأكد منه بس (نفس سيرفر الصور)؛ الصور تبقى على الجوال لين يتأكد
    if (!imagesEnabled || !signedIn || !emailVerified || _imagesBusy || store.isDemo) return;
    _imagesBusy = true;
    final uid = user!.uid;
    var changed = false;
    try {
      await _loadImageState();
      final want = <String, String>{}; // اسم ← مسار على الجوال
      void add(String? path) {
        final name = ImageFiles.nameOf(path);
        if (name != null && !_uploaded.contains(name) && _fileExists(path!)) want[name] = path;
      }

      for (final p in store.products) {
        if (DemoData.isDemoId(p.id)) continue;
        add(p.invoiceImage);
        add(p.warrantyImage);
      }
      for (final c in store.claims) {
        if (DemoData.isDemoId(c.id)) continue;
        c.images.forEach(add);
      }
      imagesPending = want.length;
      notifyListeners();

      for (final e in want.entries) {
        final file = File(e.value);
        final size = file.lengthSync();
        if (size == 0 || size > ImageFiles.maxBytes) {
          imagesPending--; // كبيرة زيادة: تبقى على الجوال (وفي ملف النسخة الاحتياطية)
          continue;
        }
        Limits.imageUploads.hit(); // سقف يومي (القاعدة 16)
        await _images!.upload(_imagePath(uid, e.key), file, ImageFiles.contentType(e.key)!).timeout(const Duration(seconds: 90));
        _uploaded.add(e.key);
        imagesPending--;
        changed = true;
        await _saveImageState();
        notifyListeners();
      }

      // صور انحذفت فواتيرها أو تبدلت: تنحذف من السحابة (بعد أول مزامنة بس، عشان ما نحذف شي ما نزل للحين)
      if (_pulledOnce) {
        // فواتير وطلبات انحذفت: أسماء صورها ما عادت مستخدمة
        _refs.removeWhere((key, _) => store.byId(key.split(':')[1]) == null);
        _claimRefs.removeWhere((id, _) => store.claimById(id) == null);
        _restoring.removeWhere((key) => key.startsWith('p:') ? store.byId(key.split(':')[1]) == null : store.claimById(key.substring(2)) == null);
        final used = <String>{
          ..._refs.values,
          for (final l in _claimRefs.values) ...l,
          for (final p in store.products) ...[ImageFiles.nameOf(p.invoiceImage), ImageFiles.nameOf(p.warrantyImage)].whereType<String>(),
          for (final c in store.claims) ...c.images.map(ImageFiles.nameOf).whereType<String>(),
        };
        for (final name in _uploaded.difference(used).toList()) {
          await _images!.delete(_imagePath(uid, name)).timeout(const Duration(seconds: 30));
          _uploaded.remove(name);
          await _saveImageState();
        }
      }
      imagesUnavailable = false;
      imagesError = null;
      _imageFailures = 0;
    } catch (e) {
      imagesError = e is ImageStorageException ? e.code : '${e.runtimeType}';
      // سيرفر الصور مو جاهز (أو الدخول انرفض): نحاول بعدين بس بهدوء
      imagesUnavailable = e is ImageStorageException && e.unavailable;
      debugPrint('Cloud.syncImages failed: $imagesError');
      _scheduleImageRetry(slow: imagesUnavailable || e is RateLimited);
    } finally {
      _imagesBusy = false;
      notifyListeners();
    }
    if (changed && signedIn) await _push(); // أسماء الصور الجديدة ترتفع مع الفواتير
  }

  void _scheduleImageRetry({bool slow = false}) {
    _imageRetry?.cancel();
    final delay = slow ? retryDelays.last : retryDelays[_imageFailures.clamp(0, retryDelays.length - 1)];
    _imageFailures++;
    _imageRetry = Timer(delay, () => unawaited(syncImages()));
  }

  /// جوال جديد: ينزّل صور الفواتير من الحساب ويربطها بالفواتير.
  Future<void> _restoreImages() async {
    final images = _images;
    final uid = user?.uid;
    if (images == null || uid == null || _restoring.isEmpty || !Premium.canUse(Feature.cloudBackup)) return;
    try {
      final dir = await ImageFiles.attachmentsDir();
      Future<String?> get(String name) async {
        final file = File('${dir.path}/$name');
        if (!file.existsSync()) await images.download(_imagePath(uid, name), file).timeout(const Duration(seconds: 90));
        return file.path;
      }

      for (final key in _restoring.toList()) {
        if (key.startsWith('p:')) {
          final parts = key.split(':');
          final p = store.byId(parts[1]);
          final name = _refs[key];
          if (p == null || name == null) {
            _restoring.remove(key);
            continue;
          }
          final path = await get(name);
          _restoring.remove(key);
          store.update(parts[2] == 'invoice' ? p.copyWith(invoiceImage: path) : p.copyWith(warrantyImage: path));
        } else {
          final id = key.substring(2);
          final names = _claimRefs[id] ?? const [];
          final paths = <String>[];
          for (final n in names) {
            final path = await get(n);
            if (path != null) paths.add(path);
          }
          _restoring.remove(key);
          store.setClaimImages(id, paths);
        }
        notifyListeners();
      }
      await _saveImageState();
    } catch (e) {
      imagesError = e is ImageStorageException ? e.code : '${e.runtimeType}';
      debugPrint('Cloud.restoreImages failed: $imagesError');
      _imageRetry?.cancel();
      _imageRetry = Timer(retryDelays[1], () => unawaited(_restoreImages()));
      notifyListeners();
    }
  }

  /// للاختبارات: كم صورة تنتظر تنزل.
  @visibleForTesting
  int get imagesRestoring => _restoring.length;

  /// Firestore يقبل 500 عملية بالدفعة الوحدة.
  Future<void> _commit(List<void Function(WriteBatch)> ops) async {
    for (var i = 0; i < ops.length; i += 450) {
      final batch = _db!.batch();
      for (final op in ops.skip(i).take(450)) {
        op(batch);
      }
      await batch.commit();
    }
  }

  static String _enc(Map<String, dynamic> j) => jsonEncode(j);

  /// اللي يرتفع للسحابة: بدون البيانات التجريبية، وبدون عناصر أرقامها أو قيمها غلط
  /// (عشان عنصر واحد خربان ما يطيّح الدفعة كلها)، وبدون مسارات الصور.
  Map<String, String> _snapshot(List items) => {
        for (final j in items.cast<Map>())
          if (validId(j['id'] as String) && !DemoData.isDemoId(j['id'] as String) && _validNumbers(j))
            j['id'] as String: jsonEncode(_withImageRefs(j.cast<String, dynamic>(), toCloud(j.cast<String, dynamic>()))),
      };

  /// رقم المستند: أرقام (store.newId) بحد 64 — نفس القاعدة في firestore.rules.
  static bool validId(String id) => RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id);

  static bool _validNumbers(Map j) {
    bool ok(Object? v, {bool nullable = false}) => v == null ? nullable : v is num && v.isFinite && v >= 0 && v <= 100000000;
    if (j.containsKey('price')) return ok(j['price']) && ok(j['vat'], nullable: true) && ((j['vat'] as num?) ?? 0) <= (j['price'] as num);
    if (j.containsKey('amount')) return ok(j['amount']) && (j['amount'] as num) > 0 && (j['amount'] as num) <= Expense.maxAmount;
    return true;
  }

  /// مصروف من السحابة سليم؟ (ما نثق باللي يجي من برا)
  static bool _expenseOk(Map<String, dynamic> d) {
    try {
      final e = Expense.fromJson(d);
      return e.amount > 0 && e.amount <= Expense.maxAmount && e.merchant.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// نسخة السحابة من الفاتورة/الطلب: بدون مسارات الصور (الصور على الجوال بس — القاعدة 13).
  @visibleForTesting
  static Map<String, dynamic> toCloud(Map<String, dynamic> j) => {
        for (final e in j.entries)
          if (e.key != 'invoiceImage' && e.key != 'warrantyImage' && e.key != 'images' && e.key != 'updatedAt')
            e.key: e.key == 'reminders' && e.value is List ? [for (final r in (e.value as List).toSet()) if (const {1, 7, 30}.contains(r)) r] : e.value,
      };

  void _set({required bool syncing}) {
    this.syncing = syncing;
    notifyListeners();
  }
}

/// رسالة مفهومة لأخطاء تسجيل الدخول.
String authMessage(Object e) {
  if (e is RateLimited) return e.message;
  if (e is FirebaseAuthException) {
    return switch (e.code) {
      'invalid-email' => 'صيغة الإيميل غير صحيحة',
      'user-not-found' || 'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' => 'الإيميل أو كلمة المرور غير صحيحة',
      'email-already-in-use' => 'هذا الإيميل مسجّل من قبل — سجّل دخول',
      'weak-password' => 'كلمة المرور ضعيفة — 8 أحرف على الأقل',
      'too-many-requests' => 'محاولات كثيرة، انتظر شوي وحاول مرة ثانية',
      'network-request-failed' => 'النت ضعيف أو مقطوع — جرّبنا 3 مرات. تأكد من اتصالك وحاول مرة ثانية',
      'user-disabled' => 'هذا الحساب موقوف',
      'requires-recent-login' => 'سجّل دخول من جديد وحاول مرة ثانية',
      _ => 'صار خطأ (${e.code})',
    };
  }
  return 'صار خطأ، حاول مرة ثانية';
}
