import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_config.dart';
import 'image_backup.dart';
import 'photo_clean.dart';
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

  /// أقصى انتظار لتنزيل بيانات الحساب (ممكن تكون مئات الفواتير على نت ضعيف).
  static const pullTimeout = Duration(seconds: 60);

  /// أقصى وقت نخلي المستخدم ينتظر عند الحفظ أو الخروج (المزامنة تكمل وراه).
  static const userWait = Duration(seconds: 15);

  /// انتظار متزايد بين المحاولات لما يفشل الرفع (ما نغرق السيرفر لو النت مقطوع أو فيه ضغط).
  static const retryDelays = [Duration(seconds: 5), Duration(seconds: 15), Duration(seconds: 30), Duration(minutes: 1), Duration(minutes: 2), Duration(minutes: 5)];

  /// آخر نسخة أكّدها السيرفر (المفتاح ← المحتوى) عشان نرفع اللي تغيّر بس.
  /// المفتاح نفس [AppStore.touched]: 'p:رقم' فاتورة، 'c:رقم' طلب، 'e:رقم' مصروف، 'd:رقم' وثيقة، و'n' الاسم، و'b' الميزانية.
  Map<String, String> _sent = {};
  static const _cols = {'p': 'products', 'c': 'claims', 'e': 'expenses', 'd': 'documents'};

  /// نزّلنا نسخة الحساب في هذي الجلسة؟ قبلها ما نرفع ولا نحذف شي: ما نعرف وش تغيّر في السحابة.
  bool _pulledOnce = false;

  /// نطلع من الحساب أو نحذفه الحين: ولا مزامنة تبدأ.
  bool _closing = false;

  /// يزيد مع كل خروج أو تبديل حساب. أي مزامنة بدأت قبله توقف أول ما ترجع من النت، عشان بيانات الحساب
  /// القديم ما تنكتب على الجوال بعد ما مسحناه، ولا تختلط مع الحساب الجاي.
  int _epoch = 0;

  /// نكتب في store من السحابة الحين (مو تعديل من المستخدم).
  bool _applying = false;

  bool syncing = false;
  DateTime? lastSync;
  String? lastError;

  // ─── نسخة الصور (الميزة 2) ───
  ImageStorage? _images;

  /// أسماء الصور الموجودة في السحابة (رفعها هذا الجوال أو استرجعها).
  Set<String> _uploaded = {};

  /// صور بدأنا نرفعها وما وصلنا تأكيد. لو النت انقطع بعد ما وصلت، لازم تنحذف مع فاتورتها أو مع الحساب.
  Set<String> _started = {};

  /// صور حذفناها من السحابة واسمها باقي في فاتورتها (حذف حساب ما كمل): لو كمّل المستخدم بحسابه ترتفع من جديد.
  Set<String> _gone = {};

  /// أسماء صور في مستندات ما قدرنا نقراها: ما نحذف صورها.
  final Set<String> _heldRefs = {};

  /// اسم الصورة في السحابة لكل فاتورة: 'p:{id}:invoice' أو 'p:{id}:warranty' ← الاسم.
  final Map<String, String> _refs = {};

  /// أسماء صور كل طلب صيانة في السحابة.
  final Map<String, List<String>> _claimRefs = {};

  /// صور موجودة في السحابة وتنتظر تنزل على هذا الجوال (جوال جديد).
  final Set<String> _restoring = {};
  String? _imageStateUid;
  bool _imagesBusy = false;
  Future<void> _imageWork = Future.value();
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
  bool get _open => signedIn && !_closing;

  /// الإيميل متأكد منه؟ (ضغط الرابط اللي وصله عند التسجيل). نسخة الصور تنتظره:
  /// سيرفر الصور يرفض الرفع بدونه، عشان حساب بإيميل وهمي ما يعبي التخزين ويكلّف.
  bool get emailVerified => user?.emailVerified ?? false;

  /// يتأكد من السيرفر لو المستخدم ضغط رابط التأكيد، ويجدد التوكن عشان يحمل التأكيد.
  Future<bool> checkVerified() async {
    final u = user;
    if (u == null) return false;
    if (!u.emailVerified) {
      await retryNetwork(u.reload);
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
    await retryNetwork(u.sendEmailVerification);
  }

  Future<void> init() async {
    final options = FirebaseConfig.options;
    if (options == null) return;
    store.setCloudProject(options.projectId);
    try {
      await Firebase.initializeApp(options: options);
      // بدون نسخة Firestore على قرص الجوال: التطبيق عنده نسخته (store)، وكذا ما يبقى شي بعد الخروج.
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
      await setLanguage();
      await dropGhostSession(FirebaseAuth.instance);
      attach(FirebaseAuth.instance, FirebaseFirestore.instance, images: ImageFiles.cloudEnabled ? S3ImageStorage(endpoint: Uri.parse(S3Config.endpoint), idToken: () async => FirebaseAuth.instance.currentUser?.getIdToken()) : null);
    } catch (e) {
      debugPrint('Cloud.init failed: ${e.runtimeType}');
    }
  }

  /// إيميلات التأكيد و«نسيت كلمة المرور» توصل بلغة التطبيق.
  Future<void> setLanguage() async {
    if (FirebaseConfig.options == null || Firebase.apps.isEmpty) return;
    try {
      await FirebaseAuth.instance.setLanguageCode(Lang.code);
    } catch (e) {
      debugPrint('Cloud.setLanguage failed: ${e.runtimeType}');
    }
  }

  /// الآيفون يحتفظ بجلسة الدخول (Keychain) حتى لو انحذف التطبيق. أول ما ينزل من جديد كانت تكمل لحالها،
  /// وتنزل فواتير الحساب القديم على جوال ما سجّل فيه أحد دخول (مثل جوال انباع أو انعطى لأحد).
  /// الجلسة تكمل بس لو التطبيق نفسه يذكر إن هذا الحساب هو اللي مسجّل دخوله.
  @visibleForTesting
  static Future<void> dropGhostSession(FirebaseAuth auth) async {
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    if (!store.ownsSession(uid)) return auth.signOut();
    if (store.ownerUid == null) store.setOwner(uid); // من نسخة قديمة ما كانت تسجّل صاحب البيانات
  }

  /// يربط الخدمات (منفصلة عشان الاختبارات تمرر نسخ وهمية).
  @visibleForTesting
  void attach(FirebaseAuth auth, FirebaseFirestore db, {ImageStorage? images}) {
    _auth = auth;
    _db = db;
    _images = images;
    _forget();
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
      await cred.user?.updateDisplayName(cleanShort(name, max: TextLimits.name));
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

  /// يطلع من الحساب. [force] = بدون محاولة رفع أخيرة (الشاشة حاولت قبلها وسألت المستخدم).
  Future<void> signOut({bool force = false}) async {
    if (!force) await flush();
    await _close(() async => _auth?.signOut());
  }

  /// يوقف كل مزامنة شغّالة أو مجدولة، يشغّل [job]، وبعده ينسى كل اللي يعرفه عن الحساب.
  Future<void> _close(Future<void> Function() job) async {
    _closing = true;
    _epoch++;
    _debounce?.cancel();
    _retry?.cancel();
    _imageRetry?.cancel();
    try {
      await job();
    } finally {
      _forget();
      _closing = false;
      _set(syncing: false);
    }
  }

  void _forget() {
    _epoch++;
    _chain = Future.value(true); // الدخول الجاي ما ينتظر طلب معلّق من الجلسة القديمة
    _debounce?.cancel();
    _retry?.cancel();
    _failures = 0;
    _sent = {};
    _pulledOnce = false;
    lastSync = null;
    lastError = null;
    _clearImageState();
  }

  /// يحذف الحساب وكل بياناته من السحابة (يطلب كلمة المرور للتأكيد).
  ///
  /// الترتيب مهم: نقرا المستندات، نحذف الصور، وبعدها المستندات، وآخر شي الحساب نفسه. أي خطوة تفشل توقف الباقي
  /// وتوصل للمستخدم، والحساب باقي فيقدر يعيد. قبل، صورة ما انحذفت كانت تنتخطى بصمت وتبقى في السحابة للأبد.
  Future<void> deleteAccount(String password) async {
    final u = user;
    if (u == null) return;
    if (_closing) throw StateError('closing');
    Limits.signIn.hit(); // جوال مفتوح بيد أحد ثاني: ما يقدر يخمّن كلمة المرور من هنا
    await retryNetwork(() => u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email ?? '', password: password)));
    Limits.signIn.reset();
    // اللي بدأ يرتفع قبل لازم يخلص أول: كتابة توصل بعد الحذف تبقى في السحابة بدون صاحب
    final running = Future.wait<Object?>([_chain, _imageWork]);
    try {
      await _close(() async {
        await running.timeout(userWait);
        await _loadImageState();
        final doc = _db!.collection('users').doc(u.uid);
        final refs = <DocumentReference<Object?>>[];
        final images = <String>{..._uploaded, ..._started, ..._refs.values, for (final l in _claimRefs.values) ...l};
        for (final name in _cols.values) {
          final snap = await doc.collection(name).get(const GetOptions(source: Source.server)).timeout(pullTimeout);
          for (final d in snap.docs) {
            refs.add(d.reference);
            images.addAll(_refsIn(d.data()));
          }
        }
        await _deleteImages(u.uid, images);
        // لو ما كمل الحذف والحساب باقي: اللي على الجوال يرتفع من جديد، وما ينحسب «انحذف من جوال ثاني»
        store.setSynced(false);
        for (var i = 0; i < refs.length; i += _batchMax) {
          final batch = _db!.batch();
          refs.skip(i).take(_batchMax).forEach(batch.delete);
          await batch.commit().timeout(serverTimeout);
        }
        await doc.delete().timeout(serverTimeout);
        await u.delete().timeout(serverTimeout);
        await (await SharedPreferences.getInstance()).remove(_imageStateKey(u.uid));
        await _auth?.signOut();
      });
    } catch (e) {
      debugPrint('Cloud.deleteAccount failed: ${e is FirebaseException ? e.code : e.runtimeType}');
      if (signedIn) _scheduleRetry(); // الحساب باقي: نرجع نزامن، واللي انحذف من المستندات يرتفع من الجوال
      if (e is TimeoutException || (e is FirebaseException && e is! FirebaseAuthException)) throw FirebaseAuthException(code: 'network-request-failed');
      rethrow;
    }
  }

  /// لما يقول سيرفر الصور «طلبات كثيرة» (60 بالدقيقة) ننتظر ونكمل.
  @visibleForTesting
  static Duration rateWait = const Duration(seconds: 15);

  Future<void> _deleteImages(String uid, Set<String> names) async {
    final storage = _images;
    if (storage == null || names.isEmpty) return;
    try {
      for (final name in names) {
        for (var i = 0;; i++) {
          try {
            await storage.delete(_imagePath(uid, name)).timeout(const Duration(seconds: 30));
            _uploaded.remove(name);
            _started.remove(name);
            _gone.add(name);
            break;
          } on ImageStorageException catch (e) {
            if (e.code == 'object-not-found') break;
            if (e.unavailable) {
              // سيرفر الصور نفسه مقفل أو يرفض: حق المستخدم إن حسابه ينحذف، وصوره تنمسح يدويًا (aws/README.md)
              debugPrint('Cloud.deleteImages unavailable: ${e.code}');
              return;
            }
            if (e.code != 'rate-limited') throw FirebaseAuthException(code: 'network-request-failed');
            if (i >= 8) throw FirebaseAuthException(code: 'too-many-requests');
            await Future<void>.delayed(rateWait);
          }
        }
      }
    } finally {
      await _saveImageState(); // لو وقفنا بالنص: نذكر وش انحذف
    }
  }

  FirebaseAuth _need() {
    final a = _auth;
    if (a == null) throw StateError('Firebase غير مربوط');
    return a;
  }

  Future<void> _afterSignIn({String? name}) async {
    final u = user!;
    // البيانات اللي على الجوال لحساب ثاني (مثلًا الجلسة انتهت بدون «تسجيل خروج»): ما تندمج في هذا الحساب.
    final moved = store.movedEmail;
    final someoneElse = store.ownerUid != null ? store.ownerUid != u.uid : moved != null && moved.toLowerCase() != (u.email ?? '').toLowerCase();
    if (someoneElse) {
      _applying = true;
      try {
        await store.wipeDevice();
      } finally {
        _applying = false;
      }
      _forget();
    }
    store.setOwner(u.uid);
    store.clearMoved();
    store.login(email: u.email ?? '', name: name ?? u.displayName);
    await pull();
  }

  // ─────────────────────────────── المزامنة ───────────────────────────────

  DocumentReference<Map<String, dynamic>> get _me => _db!.collection('users').doc(user!.uid);

  /// كل المزامنة بالدور (وحدة بالمرة): ما ترتفع نفس البيانات مرتين، ولا يتداخل التنزيل مع الرفع.
  Future<bool> _enqueue(Future<bool> Function() job) => _chain = _chain.then((_) => job(), onError: (_) => job());

  /// يجيب بيانات الحساب ويدمجها مع اللي على الجوال، ويرفع الناقص.
  Future<void> pull() => _enqueue(_pullOnce);

  /// رفع التعديلات. لو ما نزّلنا نسخة الحساب للحين (مثلًا التطبيق انفتح بدون نت) ننزّلها ونندمج معها أول:
  /// قبل، كان يرفع كل اللي على الجوال فوق تعديلات جوالك الثاني.
  Future<bool> _push() => _enqueue(() => _pulledOnce ? _pushOnce() : _pullOnce());

  Future<bool> _pullOnce() async {
    if (!_open) return false;
    final epoch = _epoch;
    bool stale() => epoch != _epoch; // طلع من الحساب وإحنا ننتظر النت: ما نكتب شي
    _set(syncing: true);
    try {
      // التوكن (JWT) عمره ساعة ويتجدد لحاله؛ هنا نجدده من السيرفر غصب عشان نعرف لو الحساب انحذف أو انوقف.
      if (!await _sessionValid() || stale()) return false;
      await _loadImageState();
      if (stale()) return false;
      // من السيرفر بس: على نت ضعيف ممكن Firestore يرجّع قائمة فاضية من ذاكرته، فنحسب إن الحساب فاضي
      const server = GetOptions(source: Source.server);
      final me = _me;
      final results = await Future.wait<Object>([me.get(server), for (final c in _cols.values) me.collection(c).get(server)]).timeout(pullTimeout);
      if (stale()) return false;

      final unread = <String>{}; // موجودة في السحابة بس ما قدرنا نقراها
      Map<String, Map<String, dynamic>> docs(int i, bool Function(Map<String, dynamic>) ok) {
        final out = <String, Map<String, dynamic>>{};
        for (final d in (results[i] as QuerySnapshot<Map<String, dynamic>>).docs) {
          // اللي يجي من السحابة ما نثق فيه: مسارات الملفات تنشال، والمستند الخربان ينتخطى لحاله (قبل، واحد كان يوقف الكل)
          final j = _cleanRefs(toCloud(d.data()));
          if (validId(d.id) && j['id'] == d.id && ok(j)) {
            out[d.id] = j;
          } else {
            _heldRefs.addAll(_refsIn(j));
            unread.add('${_cols.keys.elementAt(i - 1)}:${d.id}');
            debugPrint('Cloud.pull: skipped a bad document');
          }
        }
        return out;
      }

      final remoteP = docs(1, _productOk), remoteC = docs(2, _claimOk), remoteE = docs(3, _expenseOk), remoteD = docs(4, _docOk);
      final profile = (results[0] as DocumentSnapshot<Map<String, dynamic>>).data();
      final remoteName = profile?['name'];
      final remoteBudget = AppStore.validBudget(profile?['budget']) ? (profile!['budget'] as num).toDouble() : null;
      final touched = store.touched;
      _applying = true;
      try {
        if (remoteName is String && remoteName.isNotEmpty && !touched.contains('n')) store.setName(remoteName, fromCloud: true);
        // ما هي في السحابة: انشالت من جوال ثاني، إلا لو هذي أول مزامنة (حددها قبل ما يسجّل) فترتفع
        if (!touched.contains('b') && (remoteBudget != null || store.synced)) store.setBudget(remoteBudget, fromCloud: true);
        if (store.isDemo) {
          // البيانات التجريبية ما ترتفع للسحابة: إذا الحساب فيه بيانات نعرضها بدالها
          if (remoteP.isNotEmpty || remoteC.isNotEmpty || remoteE.isNotEmpty || remoteD.isNotEmpty) {
            _rememberRemoteImages(remoteP, remoteC, const {}, const {});
            store.replaceAll(remoteP.values, remoteC.values, remoteE.values, remoteD.values);
          }
          _sent = _now();
          if (remoteBudget == null) _sent.remove('b'); // ترتفع مع أول فاتورة له
        } else {
          // دمج: اللي في السحابة يغلب، واللي على الجوال بس يرتفع. إلا اللي عدّله المستخدم هنا وما وصل للسحابة
          // (نسخته تبقى)، واللي حذفه هنا وما وصل حذفه (ما يرجع).
          // مسارات الصور ما تنحفظ في السحابة (مكانها على هذا الجوال بس)، فنرجّعها من النسخة اللي على الجوال.
          // واللي السيرفر كان مأكّده وما عاد عنده = انحذف من جوالك الثاني، فينحذف هنا بعد (قبل، كان يرجع يرتفع من هنا).
          final confirmed = store.synced ? _now().keys.toSet() : const <String>{};
          bool deletedElsewhere(String key) => confirmed.contains(key) && !touched.contains(key) && !unread.contains(key);
          final local = store.backupData();
          Map<String, Map<String, dynamic>> here(String col) => {for (final j in local[col] as List) (j as Map)['id'] as String: j.cast<String, dynamic>()};
          Map<String, Map<String, dynamic>> merge(String k, Map<String, Map<String, dynamic>> remote, Map<String, Map<String, dynamic>> mine, List<String> paths) => {
                for (final e in mine.entries)
                  if (remote.containsKey(e.key) || !deletedElsewhere('$k:${e.key}')) e.key: e.value,
                for (final e in remote.entries)
                  if (!touched.contains('$k:${e.key}')) e.key: {...e.value, for (final p in paths) p: mine[e.key]?[p]},
              };
          final localP = here('products'), localC = here('claims');
          _sent = {
            for (final (k, docs) in [('p', remoteP), ('c', remoteC), ('e', remoteE), ('d', remoteD)])
              for (final e in docs.entries) '$k:${e.key}': _enc(e.value),
            if (remoteName is String) 'n': remoteName,
            if (remoteBudget != null) 'b': '$remoteBudget',
          };
          _rememberRemoteImages(remoteP, remoteC, localP, localC);
          store.replaceAll(
            merge('p', remoteP, localP, const ['invoiceImage', 'warrantyImage']).values,
            merge('c', remoteC, localC, const ['images']).values,
            merge('e', remoteE, here('expenses'), const []).values,
            merge('d', remoteD, here('documents'), const []).values,
          );
        }
      } finally {
        _applying = false;
      }
      _pulledOnce = true;
      final ok = await _pushOnce();
      if (stale()) return false;
      unawaited(_restoreImages());
      return ok;
    } catch (e) {
      if (stale()) return false;
      lastError = e is TimeoutException ? 'timeout' : '$e';
      debugPrint('Cloud.pull failed: ${e.runtimeType}');
      _scheduleRetry();
      return false;
    } finally {
      if (!stale()) _set(syncing: false);
    }
  }

  /// الجلسة صالحة؟ يجدد التوكن من السيرفر؛ لو الحساب انحذف أو انوقف من مكان ثاني نطلّعه.
  Future<bool> _sessionValid() async {
    try {
      await user?.getIdToken(true).timeout(pullTimeout);
      return true;
    } on FirebaseAuthException catch (e) {
      // INVALID_REFRESH_TOKEN يوصل كخطأ عام، والسبب في نص الرسالة
      if (const {'user-disabled', 'user-not-found', 'user-token-expired', 'invalid-user-token'}.contains(e.code) || (e.message ?? '').contains('INVALID_REFRESH_TOKEN')) {
        await _close(() async => _auth?.signOut()); // بدون رفع: السيرفر بيرفض أصلًا
        lastError = e.code;
        return false;
      }
      rethrow;
    }
  }

  void _onStoreChange() {
    if (!_open || _applying) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), () => unawaited(_push()));
  }

  /// يرفع أي تعديل ما ارتفع للحين (يُستدعى قبل الخروج)، وما ينتظر أكثر من [userWait].
  Future<void> flush() async {
    if ((_debounce?.isActive ?? false) || pending) {
      _debounce?.cancel();
      await _push().timeout(userWait, onTimeout: () => false);
    }
  }

  /// فيه تعديلات على الجوال ما أكّدها السيرفر للحين؟
  bool get pending {
    if (!signedIn || store.isDemo) return false;
    // ما نزّلنا نسخة الحساب للحين (بدون نت): نعرف من اللي مسجّل على الجوال
    if (!_pulledOnce) return store.touched.isNotEmpty || !store.synced;
    return !mapEquals(_now(), _sent);
  }

  /// بيانات حساب على هذا الجوال، وفيها تعديل بيضيع لو انمسحت الحين؟ (حتى لو جلسة الحساب انتهت)
  bool get unsaved => signedIn ? pending : store.ownerUid != null && (store.touched.isNotEmpty || !store.synced);

  /// حالة فاتورة وحدة: السيرفر أكّدها، أو تنتظر النت، أو على الجوال بس.
  SaveResult statusOf(String productId) {
    if (!signedIn || store.isDemo) return SaveResult.local;
    final p = store.byId(productId);
    if (p == null) return SaveResult.local;
    final key = 'p:$productId';
    if (!_pulledOnce) return store.synced && !store.touched.contains(key) ? SaveResult.synced : SaveResult.pending;
    final now = _snapshot([p.toJson()])[productId];
    return now != null && _sent[key] == now ? SaveResult.synced : SaveResult.pending;
  }

  /// يرفع الحين وينتظر تأكيد السيرفر (بحد [userWait]) — نستخدمه قبل ما نقول للمستخدم «تم».
  /// البيانات انحفظت على الجوال قبلها، فلو النت مقطوع ما يضيع شي: ترتفع لحالها لما يرجع.
  Future<SaveResult> saveNow() async {
    if (!signedIn || store.isDemo) return SaveResult.local;
    _debounce?.cancel();
    final ok = await _push().timeout(userWait, onTimeout: () => false);
    return ok && !pending ? SaveResult.synced : SaveResult.pending;
  }

  void _scheduleRetry() {
    _retry?.cancel();
    final delay = retryDelays[_failures.clamp(0, retryDelays.length - 1)];
    _failures++;
    _retry = Timer(delay, () {
      if (_open && (pending || !_pulledOnce)) unawaited(_push());
    });
  }

  /// كل اللي على الجوال بالشكل اللي يرتفع (بدون التجريبي). المفاتيح نفس [_sent].
  Map<String, String> _now() {
    final data = store.backupData();
    return {
      for (final c in _cols.entries)
        for (final e in _snapshot(data[c.value] as List).entries) '${c.key}:${e.key}': e.value,
      'n': store.userName,
      if (store.budget != null) 'b': '${store.budget}',
    };
  }

  /// اللي السيرفر أكّده ما عاد نحتاج نتذكره. واللي ما ينقبل يرتفع (أرقامه غلط) يبقى: ما وصل للسحابة.
  void _settled() {
    final now = _now();
    final here = store.allKeys.toSet();
    store.setTouched({for (final k in store.touched) if (now[k] != _sent[k] || (now[k] == null && here.contains(k))) k});
    if (mapEquals(now, _sent)) store.setSynced();
  }

  Future<bool> _pushOnce() async {
    if (!_open) return false;
    if (store.isDemo) return true; // ما نرفع البيانات التجريبية
    final epoch = _epoch;
    Object? error;
    try {
      final now = _now();
      final changed = [for (final k in {...now.keys, ..._sent.keys}) if (now[k] != _sent[k]) k];
      _splits = 0;
      for (var i = 0; i < changed.length; i += _batchMax) {
        error = await _commit(changed.skip(i).take(_batchMax).toList(), now, epoch) ?? error;
      }
    } catch (e) {
      error = e;
    }
    if (epoch != _epoch) return false;
    _settled();
    if (error != null) {
      lastError = error is TimeoutException ? 'timeout' : '$error';
      debugPrint('Cloud.push failed: ${error is FirebaseException ? error.code : error.runtimeType}');
      _scheduleRetry();
      notifyListeners();
      return false;
    }
    lastSync = DateTime.now();
    lastError = null;
    _failures = 0;
    _retry?.cancel();
    notifyListeners();
    unawaited(syncImages());
    return true;
  }

  /// لما يرجع المستخدم للتطبيق: نرفع اللي ما ارتفع (لو النت رجع وهو برا).
  void onResume() {
    if (!_open) return;
    if (pending || !_pulledOnce) {
      _failures = 0;
      unawaited(_push());
    }
    // رجع من الإيميل بعد ما ضغط رابط التأكيد؟
    if (!emailVerified) unawaited(checkVerified().then((_) {}, onError: (_) {}));
    if (imagesPending > 0 || _restoring.isNotEmpty) {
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
    _started = {};
    _gone = {};
    _heldRefs.clear();
    _imageStateUid = null;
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
      Set<String> names(String k) => {for (final n in (j[k] as List? ?? const [])) if (n is String && ImageFiles.validName.hasMatch(n)) n};
      _uploaded = names('uploaded');
      _started = names('started');
      _gone = names('gone');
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
    await (await SharedPreferences.getInstance()).setString(_imageStateKey(uid), jsonEncode({'uploaded': _uploaded.toList(), 'started': _started.toList(), 'gone': _gone.toList(), 'refs': _refs, 'claimRefs': _claimRefs}));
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
        if (!_gone.contains(ref)) _uploaded.add(ref);
        final local = localP[e.key]?[pathKey];
        if (local is! String || !_fileExists(local)) _restoring.add(key);
      }
    }
    for (final e in remoteC.entries) {
      final refs = e.value['imageRefs'];
      if (refs is! List || refs.isEmpty) continue;
      _claimRefs[e.key] = refs.cast<String>();
      _uploaded.addAll(refs.cast<String>().where((n) => !_gone.contains(n)));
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
    if (!imagesEnabled || !_open || !emailVerified || _imagesBusy || store.isDemo) return;
    _imagesBusy = true;
    final done = Completer<void>();
    _imageWork = done.future; // حذف الحساب ينتظرها
    final uid = user!.uid, epoch = _epoch;
    bool stale() => epoch != _epoch;
    var changed = false;
    try {
      await _loadImageState();
      if (stale()) return;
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
        await PhotoClean.cleanFile(file); // صورة انحفظت قبل ما نبدأ نشيل موقع التصوير
        if (stale()) return;
        final size = file.lengthSync();
        if (size == 0 || size > ImageFiles.maxBytes) {
          imagesPending--; // كبيرة زيادة: تبقى على الجوال (وفي ملف النسخة الاحتياطية)
          continue;
        }
        Limits.imageUploads.hit(); // سقف يومي (القاعدة 16)
        _started.add(e.key);
        await _saveImageState();
        if (stale()) return;
        await _images!.upload(_imagePath(uid, e.key), file, ImageFiles.contentType(e.key)!).timeout(const Duration(seconds: 90));
        if (stale()) return;
        _uploaded.add(e.key);
        _started.remove(e.key);
        _gone.remove(e.key);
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
          ..._heldRefs,
          ..._refs.values,
          for (final l in _claimRefs.values) ...l,
          for (final p in store.products) ...[ImageFiles.nameOf(p.invoiceImage), ImageFiles.nameOf(p.warrantyImage)].whereType<String>(),
          for (final c in store.claims) ...c.images.map(ImageFiles.nameOf).whereType<String>(),
        };
        for (final name in {..._uploaded, ..._started}.difference(used)) {
          await _images!.delete(_imagePath(uid, name)).timeout(const Duration(seconds: 30));
          if (stale()) return;
          _uploaded.remove(name);
          _started.remove(name);
          await _saveImageState();
          if (stale()) return;
        }
      }
      imagesUnavailable = false;
      imagesError = null;
      _imageFailures = 0;
    } catch (e) {
      if (stale()) return;
      imagesError = e is ImageStorageException ? e.code : '${e.runtimeType}';
      // سيرفر الصور مو جاهز (أو الدخول انرفض): نحاول بعدين بس بهدوء
      imagesUnavailable = e is ImageStorageException && e.unavailable;
      debugPrint('Cloud.syncImages failed: $imagesError');
      _scheduleImageRetry(slow: imagesUnavailable || e is RateLimited);
    } finally {
      _imagesBusy = false;
      done.complete();
      notifyListeners();
      if (stale()) unawaited(syncImages()); // دخل حساب ثاني وإحنا مشغولين: دوره الحين
    }
    if (changed && _open) await _push(); // أسماء الصور الجديدة ترتفع مع الفواتير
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
    if (images == null || !_open || _restoring.isEmpty || !Premium.canUse(Feature.cloudBackup)) return;
    final uid = user!.uid, epoch = _epoch;
    bool stale() => epoch != _epoch;
    try {
      final dir = await ImageFiles.attachmentsDir();

      /// يرجّع null لو طلع من الحساب وإحنا ننزّل (والصورة اللي نزلت تنمسح: الجوال انمسح خلاص).
      Future<String?> get(String name) async {
        final file = File('${dir.path}/$name');
        if (!file.existsSync()) await images.download(_imagePath(uid, name), file).timeout(const Duration(seconds: 90));
        if (!stale()) return file.path;
        if (file.existsSync()) file.deleteSync();
        return null;
      }

      for (final key in _restoring.toList()) {
        if (stale()) return;
        if (key.startsWith('p:')) {
          final parts = key.split(':');
          final name = _refs[key];
          if (store.byId(parts[1]) == null || name == null) {
            _restoring.remove(key);
            continue;
          }
          final path = await get(name);
          if (path == null) return;
          _restoring.remove(key);
          // نربطها بالفاتورة مثل ما هي الحين (ممكن المستخدم عدّلها والصورة تنزل)
          parts[2] == 'invoice' ? store.setProductImages(parts[1], invoice: path) : store.setProductImages(parts[1], warranty: path);
        } else {
          final id = key.substring(2);
          final paths = <String>[];
          for (final n in _claimRefs[id] ?? const <String>[]) {
            final path = await get(n);
            if (path == null) return;
            paths.add(path);
          }
          _restoring.remove(key);
          store.setClaimImages(id, paths);
        }
        notifyListeners();
      }
      await _saveImageState();
    } catch (e) {
      if (stale()) return;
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
  static const _batchMax = 450;
  int _splits = 0;

  /// يرفع دفعة ويسجّل اللي أكّده السيرفر منها. لو القواعد رفضتها نقسمها نصين ونعيد: مستند واحد مو مقبول يوقف
  /// لحاله والباقي يرتفع (قبل، فاتورة وحدة كانت توقف حفظ كل شي). يرجّع سبب الرفض، أو null لو وصلت كلها.
  Future<Object?> _commit(List<String> keys, Map<String, String> now, int epoch) async {
    if (epoch != _epoch || !_open) return null;
    final batch = _db!.batch();
    for (final k in keys) {
      _write(batch, k, now[k]);
    }
    try {
      await batch.commit().timeout(serverTimeout);
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      if (keys.length == 1) return e;
      if (++_splits > 40) rethrow; // مو مستند أو اثنين: كل شي مرفوض، فما نغرق السيرفر
      final half = keys.length ~/ 2;
      final a = await _commit(keys.sublist(0, half), now, epoch);
      final b = await _commit(keys.sublist(half), now, epoch);
      return a ?? b;
    }
    if (epoch != _epoch) return null;
    for (final k in keys) {
      final v = now[k];
      v == null ? _sent.remove(k) : _sent[k] = v;
    }
    return null;
  }

  /// [value] = المحتوى الجديد، أو null = انحذف من الجوال.
  void _write(WriteBatch batch, String key, String? value) {
    // updatedAt من ساعة السيرفر: القواعد تستخدمه كحد للكتابة على نفس المستند (ضد الإغراق)
    final at = {'updatedAt': FieldValue.serverTimestamp()};
    if (key == 'n') return batch.set(_me, {'name': value, ...at}, SetOptions(merge: true));
    if (key == 'b') return batch.set(_me, {'budget': value == null ? FieldValue.delete() : double.parse(value), ...at}, SetOptions(merge: true));
    final doc = _me.collection(_cols[key[0]]!).doc(key.substring(2));
    value == null ? batch.delete(doc) : batch.set(doc, {...jsonDecode(value) as Map<String, dynamic>, ...at});
  }

  /// نفس المحتوى = نفس النص، مهما كان ترتيب الحقول. السحابة ترجّع الحقول بترتيب ثاني، وبدون الترتيب هنا
  /// كانت كل الفواتير تبان «متغيرة» وترتفع من جديد مع كل فتحة للتطبيق (وتستهلك الحصة اليومية).
  static String _enc(Map<String, dynamic> j) => jsonEncode({
        for (final k in j.keys.toList()..sort())
          k: switch (j[k]) {
            final double v when v.isFinite && v == v.truncateToDouble() => v.toInt(),
            final v => v,
          },
      });

  /// اللي يرتفع للسحابة: بدون البيانات التجريبية، وبدون عناصر أرقامها أو قيمها غلط
  /// (عشان عنصر واحد خربان ما يطيّح الدفعة كلها)، وبدون مسارات الصور.
  Map<String, String> _snapshot(List items) => {
        for (final j in items.cast<Map>())
          if (validId(j['id'] as String) && !DemoData.isDemoId(j['id'] as String) && _validNumbers(j))
            j['id'] as String: _enc(_withImageRefs(j.cast<String, dynamic>(), toCloud(j.cast<String, dynamic>()))),
      };

  /// رقم المستند: أرقام (store.newId) بحد 64 — نفس القاعدة في firestore.rules.
  static bool validId(String id) => RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id);

  static bool _validNumbers(Map j) {
    bool ok(Object? v, {bool nullable = false}) => v == null ? nullable : v is num && v.isFinite && v >= 0 && v <= 100000000;
    if (j.containsKey('price')) return ok(j['price']) && ok(j['vat'], nullable: true) && ((j['vat'] as num?) ?? 0) <= (j['price'] as num);
    if (j.containsKey('amount')) return ok(j['amount']) && (j['amount'] as num) > 0 && (j['amount'] as num) <= Expense.maxAmount;
    return true;
  }

  /// مستند من السحابة سليم؟ (ما نثق باللي يجي من برا)
  static bool _ok(bool Function() read) {
    try {
      return read();
    } catch (_) {
      return false;
    }
  }

  static bool _productOk(Map<String, dynamic> d) => _ok(() => Product.fromJson(d).id.isNotEmpty);
  static bool _claimOk(Map<String, dynamic> d) => _ok(() => Claim.fromJson(d).id.isNotEmpty);
  static bool _docOk(Map<String, dynamic> d) => _ok(() => OfficialDoc.fromJson(d).id.isNotEmpty);
  static bool _expenseOk(Map<String, dynamic> d) => _ok(() {
        final e = Expense.fromJson(d);
        return e.amount > 0 && e.amount <= Expense.maxAmount;
      });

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

String get _weakPassword => tr('كلمة المرور ضعيفة — 8 أحرف على الأقل ومعها رقم', 'Weak password — use at least 8 characters, including a number');

/// رسالة مفهومة لأخطاء تسجيل الدخول.
String authMessage(Object e) {
  if (e is RateLimited) return e.message;
  if (e is FirebaseAuthException) {
    return switch (e.code) {
      'invalid-email' => tr('صيغة الإيميل غير صحيحة', 'That email address isn’t valid'),
      'user-not-found' || 'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' => tr('الإيميل أو كلمة المرور غير صحيحة', 'Incorrect email or password'),
      'email-already-in-use' => tr('هذا الإيميل مسجّل من قبل — سجّل دخول', 'This email is already registered — sign in instead'),
      'weak-password' || 'password-does-not-meet-requirements' => _weakPassword,
      // أندرويد يرسل رفض سياسة كلمة المرور كخطأ عام، والسبب في نص الرسالة
      _ when (e.message ?? '').contains('PASSWORD_DOES_NOT_MEET_REQUIREMENTS') => _weakPassword,
      'too-many-requests' => tr('محاولات كثيرة، انتظر شوي وحاول مرة ثانية', 'Too many attempts. Wait a little and try again.'),
      'network-request-failed' => tr('النت ضعيف أو مقطوع — جرّبنا 3 مرات. تأكد من اتصالك وحاول مرة ثانية', 'Weak or no connection — we tried 3 times. Check your connection and try again.'),
      'user-disabled' => tr('هذا الحساب موقوف', 'This account is disabled'),
      'requires-recent-login' => tr('سجّل دخول من جديد وحاول مرة ثانية', 'Sign in again and retry'),
      _ => tr('صار خطأ (${e.code})', 'Something went wrong (${e.code})'),
    };
  }
  return tr('صار خطأ، حاول مرة ثانية', 'Something went wrong. Please try again.');
}
