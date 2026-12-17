import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import 'bank_sms.dart';
import 'demo_data.dart';
import 'device.dart';
import 'models.dart';
import 'reminders.dart';
import 'subscriptions.dart';
import 'text_clean.dart';
import 'warranty_hint.dart';

export 'bank_sms.dart' show Expense, ExpenseCategory;
export 'demo_data.dart';
export 'models.dart';

/// سطر في تقرير المصاريف: الاسم، المجموع، عدد الفواتير، ونسبته من الإجمالي (0..1).
typedef SpendRow = ({String name, double total, int count, double share});

/// مخزن بيانات التطبيق: الفواتير وطلبات الضمان وبيانات المستخدم،
/// محفوظة على الجهاز (SharedPreferences) وتتحدث الشاشات تلقائيًا عند أي تغيير.
final store = AppStore._();

class AppStore extends ChangeNotifier {
  AppStore._();

  SharedPreferences? _prefs;
  List<Product> _products = [];
  List<Claim> _claims = [];
  Set<String> _read = {};

  String userName = '';
  String email = '';

  /// البيانات الحالية هي التجريبية وما تعدّلت (ما ترتفع للسحابة).
  bool isDemo = false;
  bool loggedIn = false;

  /// صاحب البيانات اللي على الجوال (رقم حساب Firebase). بيانات حساب ما تندمج في حساب ثاني أبد.
  String? ownerUid;
  bool onboarded = false;
  bool biometric = false;

  /// الوضع: system (حسب الجوال) أو light أو dark.
  String themeMode = 'system';

  /// لغة التطبيق: 'ar' أو 'en'. إعداد للجوال نفسه: ما يرتفع للسحابة، وما ينمسح مع تسجيل الخروج.
  String get language => Lang.code;

  /// اختار المستخدم لغة (أو مشينا على لغة جواله أول مرة)؟
  bool languageChosen = false;

  void setLanguage(String code) {
    Lang.en = code == 'en';
    languageChosen = true;
    _prefs?.setString('language', Lang.code);
    if (isDemo) _products = DemoData.seed(); // البيانات التجريبية بنفس اللغة
    if (isDemo) _saveProducts();
    notifyListeners();
  }

  List<Product> get products => List.unmodifiable(_products);
  List<Claim> get claims => List.unmodifiable(_claims);

  /// المصاريف اليومية (من رسائل البنك أو يدوي) — الأحدث أول.
  List<Expense> get expenses => [..._expenses]..sort((a, b) => b.date.compareTo(a.date));
  List<Expense> _expenses = [];

  /// مواعيد الوثائق — الأقرب انتهاءً أول.
  List<OfficialDoc> get docs => [..._docs]..sort((a, b) => a.expires.compareTo(b.expires));
  List<OfficialDoc> _docs = [];

  // ─────────────────────────────── الحفظ والتحميل ───────────────────────────────

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _products = DemoData.seed();
      damaged = true; // البيانات موجودة بس ما قدرنا نقراها الحين: ما نمسح صورها
      return;
    }
    final p = _prefs!;
    languageChosen = p.getString('language') != null;
    Lang.en = p.getString('language') == 'en';
    damaged = p.getKeys().any((k) => k.endsWith('.bad'));
    if (p.getString('products') == null) {
      _products = DemoData.seed();
      _saveProducts();
      _setDemo(true);
    } else {
      _products = _records('products', Product.fromJson);
    }
    _claims = _records('claims', Claim.fromJson);
    _expenses = _records('expenses', Expense.fromJson);
    _docs = _records('documents', OfficialDoc.fromJson);
    _read = (p.getStringList('read') ?? const []).toSet();
    _hintsDone = (p.getStringList(_hintsKey) ?? const []).toSet();
    _notSubs = (p.getStringList(_notSubsKey) ?? const []).toSet();
    budget = p.getDouble(_budgetKey);
    _touched = (p.getStringList(_touchedKey) ?? const []).toSet();
    userName = p.getString('userName') ?? '';
    email = p.getString('email') ?? '';
    isDemo = p.getBool('isDemo') ?? false;
    loggedIn = p.getBool('loggedIn') ?? false;
    ownerUid = p.getString('ownerUid');
    synced = p.getBool('synced') ?? false;
    movedEmail = p.getString(_movedKey);
    onboarded = p.getBool('onboarded') ?? false;
    biometric = p.getBool('biometric') ?? false;
    autoSms = p.getBool(BankInbox.autoKey) ?? false;
    themeMode = p.getString('themeMode') ?? 'system';
    if (p.getBool(_wipingKey) ?? false) {
      loggedIn = false;
      await wipeDevice();
    }
  }

  /// فيه سجل خربان تخطيناه وقت التحميل؟ (ما نمسح أي صورة في هالحالة)
  bool damaged = false;

  /// يقرا قائمة محفوظة. سجل واحد خربان ينتخطى بدل ما يوقف التطبيق كل ما ينفتح، ونحتفظ بالنص الأصلي في `key.bad`.
  List<T> _records<T>(String key, T Function(Map<String, dynamic>) parse) {
    final raw = _prefs!.getString(key);
    if (raw == null) return [];
    final out = <T>[];
    var bad = false;
    try {
      for (final j in jsonDecode(raw) as List) {
        try {
          out.add(parse((j as Map).cast<String, dynamic>()));
        } catch (_) {
          bad = true;
        }
      }
    } catch (_) {
      bad = true;
    }
    if (bad) {
      damaged = true;
      if (_prefs!.getString('$key.bad') == null) _prefs!.setString('$key.bad', raw);
      debugPrint('AppStore.load: bad record in $key');
    }
    return out;
  }

  // ─── اللي غيّره المستخدم وما أكّده السيرفر ───

  static const _touchedKey = 'touched';
  Set<String> _touched = {};

  /// أرقام العناصر اللي عدّلها أو حذفها المستخدم وما تأكدنا إنها وصلت لحسابه:
  /// 'p:رقم' فاتورة، 'c:رقم' طلب، 'e:رقم' مصروف، 'n' الاسم، 'd:رقم' وثيقة، 'b' الميزانية. محفوظة على الجوال: لو عدّل بدون نت وسكّر التطبيق،
  /// تعديله هو اللي يمشي لما يرجع النت (قبل، النسخة القديمة من السحابة كانت تغلبه، والمحذوف يرجع).
  Set<String> get touched => Set.unmodifiable(_touched);

  void _touch(Iterable<String> keys) {
    if (ownerUid == null) return; // بدون حساب: كل شي يرتفع أول ما يسجّل
    setTouched({..._touched, ...keys});
  }

  void setTouched(Set<String> keys) {
    if (setEquals(keys, _touched)) return;
    _touched = keys;
    _prefs?.setStringList(_touchedKey, keys.toList());
  }

  /// اللي على الجوال تطابق مع حساب [ownerUid] مرة وحدة على الأقل (يعني الباقي بس اللي في [touched]).
  bool synced = false;

  void setSynced([bool v = true]) {
    if (v == synced) return;
    synced = v;
    _prefs?.setBool('synced', v);
  }

  void _saveProducts() => _prefs?.setString('products', jsonEncode([for (final x in _products) x.toJson()]));
  void _saveClaims() => _prefs?.setString('claims', jsonEncode([for (final x in _claims) x.toJson()]));
  void _saveExpenses() => _prefs?.setString('expenses', jsonEncode([for (final x in _expenses) x.toJson()]));
  void _saveDocs() => _prefs?.setString('documents', jsonEncode([for (final x in _docs) x.toJson()]));
  void _saveUser() {
    final p = _prefs;
    if (p == null) return;
    p.setString('userName', userName);
    p.setString('email', email);
    p.setBool('loggedIn', loggedIn);
    p.setBool('onboarded', onboarded);
    p.setBool('biometric', biometric);
    p.setString('themeMode', themeMode);
  }

  void _setDemo(bool v) {
    isDemo = v;
    _prefs?.setBool('isDemo', v);
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  // ─────────────────────────────── المستخدم ───────────────────────────────

  void finishOnboarding() {
    onboarded = true;
    _saveUser();
  }

  void login({required String email, String? name}) {
    this.email = email;
    final clean = cleanShort(name, max: TextLimits.name);
    if (clean.isNotEmpty) userName = clean;
    loggedIn = true;
    onboarded = true;
    _saveUser();
    notifyListeners();
  }

  void loginAsGuest() {
    email = '';
    if (userName.isEmpty) userName = 'ضيف';
    loggedIn = true;
    onboarded = true;
    _saveUser();
    notifyListeners();
  }

  void setName(String name, {bool fromCloud = false}) {
    userName = cleanShort(name, max: TextLimits.name);
    if (!fromCloud) _touch(const ['n']);
    _saveUser();
    notifyListeners();
  }

  void setBiometric(bool v) {
    biometric = v;
    _saveUser();
    notifyListeners();
  }

  void setThemeMode(String mode) {
    themeMode = mode;
    _saveUser();
    notifyListeners();
  }

  /// جلسة Firebase هذي لصاحب البيانات اللي على الجوال؟
  /// iOS يحتفظ بالجلسة (Keychain) حتى بعد حذف التطبيق: أول ما ينزل من جديد كانت بيانات الحساب القديم
  /// تنزل وتبان لأي أحد يفتحه، حتى لو دخل «بدون حساب».
  bool ownsSession(String uid) => loggedIn && email.isNotEmpty && (ownerUid == null || ownerUid == uid);

  void setOwner(String? uid) {
    if (uid != ownerUid) {
      setTouched(const {});
      setSynced(false);
    }
    ownerUid = uid;
    if (uid == null) {
      _prefs?.remove('ownerUid');
    } else {
      _prefs?.setString('ownerUid', uid);
    }
  }

  static const _projectKey = 'cloudProject', _movedKey = 'movedEmail';

  /// الحسابات انتقلت لمشروع Firebase جديد، وبيانات هذا الجوال كانت لهذا الإيميل.
  /// حسابه القديم ما يشتغل هنا، فيسجّل من جديد: بنفس الإيميل ترتفع بياناته لحسابه الجديد، وبغيره تنمسح (لشخص ثاني).
  String? movedEmail;

  /// يتنادى عند التشغيل بمشروع السحابة الحالي. لو تغيّر، نفك البيانات من الحساب القديم **بدون ما نمسحها**:
  /// رقم الحساب (uid) يتغيّر في المشروع الجديد، وبدون هذا تنحسب بيانات شخص ثاني وتنمسح أول ما يسجّل.
  void setCloudProject(String id) {
    final p = _prefs;
    if (p == null || p.getString(_projectKey) == id) return;
    if (ownerUid != null) {
      movedEmail = email;
      p.setString(_movedKey, email);
      loggedIn = false;
      _saveUser();
      setOwner(null); // ويلغي «متزامن» و«المعدّل»: كل اللي على الجوال يرتفع أول ما يسجّل
    }
    p.setString(_projectKey, id); // آخر شي: لو تسكّر التطبيق بالنص نعيدها
  }

  void clearMoved() {
    movedEmail = null;
    _prefs?.remove(_movedKey);
  }

  /// يمسح كل بيانات المستخدم من الجوال (الفواتير والطلبات والصور والاسم والإيميل والتنبيهات) — عند الخروج أو حذف الحساب.
  Future<void> wipeDevice() async {
    await _prefs?.setBool(_wipingKey, true); // لو تسكّر التطبيق بالنص، يكمل المسح أول ما يفتح
    // صاحب البيانات ينشال **قبل** المسح: وإلا ينحسب المسح «المستخدم حذف كل فواتيره» وتنحذف من حسابه
    setOwner(null);
    clearMoved();
    clearAll();
    _read = {};
    _prefs?.setStringList('read', const []);
    _hintsDone = {};
    await _prefs?.remove(_hintsKey);
    _notSubs = {};
    await _prefs?.remove(_notSubsKey);
    _docs = [];
    _saveDocs();
    budget = null;
    await _prefs?.remove(_budgetKey);
    await _prefs?.remove(_budgetSeenKey);
    // رسائل بنك وصلت ولا انقرت للحين (فيها نص الرسالة): ما تروح للحساب الجاي
    // والتسجيل التلقائي ينطفي: موافقة صاحب الحساب هذا ما تمشي على اللي بعده
    autoSms = false;
    await _prefs?.remove(BankInbox.autoKey);
    await _prefs?.remove(BankInbox.key);
    // نسخ السجلات الخربانة، وأسماء صور الحساب في السحابة
    for (final k in _prefs?.getKeys().toList() ?? const <String>[]) {
      if (k.endsWith('.bad') || k.startsWith('imageBackup.')) await _prefs?.remove(k);
    }
    damaged = false;
    email = '';
    userName = '';
    lastInbox = null;
    _saveUser();
    await Reminders.wipe(); // تنبيه ظاهر في مركز الإشعارات فيه اسم المنتج والمتجر
    await Device.wipeLocalFiles();
    await _prefs?.remove(_wipingKey);
    notifyListeners();
  }

  static const _wipingKey = 'wiping';

  /// بعد ما يتعدّل أو ينحذف شي: صوره اللي ما عاد أحد يستخدمها تنمسح من الجوال (المحذوف ينحذف فعلًا).
  void _dropImages(Iterable<String?> paths) {
    String name(String path) => path.split('/').last;
    final used = attachmentPaths().map(name).toSet();
    final orphans = {for (final p in paths) if (p != null && !used.contains(name(p))) p};
    if (orphans.isNotEmpty) Device.deleteAttachments(orphans);
  }

  /// عند التشغيل: iOS يغيّر مجلد التطبيق مع بعض التحديثات، فنصلّح مسار كل صورة محفوظة في [dir] بنفس اسمها،
  /// وبعدها نمسح أي صورة في المجلد ما لها فاتورة ولا طلب (مثل صورة انختارت وما انحفظت).
  void tidyAttachments(Directory dir) {
    String? fix(String? path) {
      if (path == null || path.startsWith(dir.path) || File(path).existsSync()) return path;
      final here = '${dir.path}/${path.split('/').last}';
      return File(here).existsSync() ? here : path;
    }

    var changed = false;
    for (var i = 0; i < _products.length; i++) {
      final p = _products[i];
      final a = fix(p.invoiceImage), b = fix(p.warrantyImage);
      if (a == p.invoiceImage && b == p.warrantyImage) continue;
      _products[i] = p.copyWith(invoiceImage: a, warrantyImage: b);
      changed = true;
    }
    for (var i = 0; i < _claims.length; i++) {
      final images = [for (final x in _claims[i].images) fix(x)!];
      if (listEquals(images, _claims[i].images)) continue;
      _claims[i] = _claims[i].withImages(images);
      changed = true;
    }
    if (changed) {
      _saveProducts();
      _saveClaims();
    }
    if (damaged || !dir.existsSync()) return; // سجل ما انقرا: ممكن صورته موجودة، فما نمسح شي
    final used = {for (final p in attachmentPaths()) p.split('/').last};
    for (final f in dir.listSync(followLinks: false).whereType<File>()) {
      if (!used.contains(f.path.split('/').last)) f.deleteSync();
    }
  }

  void logout() {
    loggedIn = false;
    _saveUser();
    notifyListeners();
  }

  String get displayName => userName.isEmpty ? tr('مستخدم ضماني', 'Damani user') : userName == 'ضيف' ? tr('ضيف', 'Guest') : userName;
  String get initial => displayName.characters.first;

  // ─────────────────────────────── الفواتير ───────────────────────────────

  Product? byId(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  void add(Product p) {
    _setDemo(false);
    _touch(['p:${p.id}']);
    _products.add(p);
    _saveProducts();
    notifyListeners();
  }

  void update(Product p) {
    _setDemo(false);
    final i = _products.indexWhere((x) => x.id == p.id);
    if (i < 0) return;
    final old = _products[i];
    _touch(['p:${p.id}']);
    _products[i] = p;
    _saveProducts();
    _dropImages([old.invoiceImage, old.warrantyImage]);
    notifyListeners();
  }

  void remove(String id) {
    _setDemo(false);
    final p = byId(id);
    final claims = [for (final c in _claims) if (c.productId == id) c];
    _touch(['p:$id', for (final c in claims) 'c:${c.id}']);
    _products.removeWhere((x) => x.id == id);
    _claims.removeWhere((c) => c.productId == id);
    _saveProducts();
    _saveClaims();
    _dropImages([p?.invoiceImage, p?.warrantyImage, for (final c in claims) ...c.images]);
    notifyListeners();
  }

  /// يرجّع البيانات التجريبية من جديد (من صفحة حسابي). لمن يستخدم التطبيق بدون حساب بس:
  /// مع حساب، أول تعديل بعدها كان يحذف كل فواتيره الحقيقية من السحابة.
  void resetDemo() {
    if (ownerUid != null) return;
    final images = attachmentPaths();
    _setDemo(_expenses.isEmpty && _docs.isEmpty); // مصاريفه ووثائقه الحقيقية تبقى، وترتفع لو سجّل بعدين
    _products = DemoData.seed();
    _claims = [];
    _read = {};
    _saveProducts();
    _saveClaims();
    _prefs?.setStringList('read', const []);
    _dropImages(images);
    notifyListeners();
  }

  /// باقي فواتير تجريبية بين فواتيره؟
  bool get hasSamples => _products.any((p) => DemoData.isDemoId(p.id));

  /// «ابدأ بفواتيري»: يمسح الفواتير التجريبية وطلباتها بس. اللي أضافه المستخدم ما ينلمس.
  void removeSamples() {
    final images = attachmentPaths();
    final claims = [for (final c in _claims) if (DemoData.isDemoId(c.productId)) c];
    _touch([for (final c in claims) 'c:${c.id}']); // الفواتير التجريبية نفسها ما ترتفع أصلًا
    _setDemo(false);
    _products.removeWhere((p) => DemoData.isDemoId(p.id));
    _claims.removeWhere(claims.contains);
    _saveProducts();
    _saveClaims();
    _dropImages(images);
    notifyListeners();
  }

  /// أرقام كل اللي على الجوال (لـ [touched]).
  Iterable<String> get allKeys => [for (final p in _products) 'p:${p.id}', for (final c in _claims) 'c:${c.id}', for (final e in _expenses) 'e:${e.id}', for (final d in _docs) 'd:${d.id}'];

  void clearAll() {
    final images = attachmentPaths();
    _touch(allKeys);
    _setDemo(false);
    _products = [];
    _claims = [];
    _expenses = [];
    _saveProducts();
    _saveClaims();
    _saveExpenses();
    _dropImages(images);
    notifyListeners();
  }

  /// يستبدل كل البيانات (من السحابة).
  void replaceAll(Iterable<Map<String, dynamic>> products, Iterable<Map<String, dynamic>> claims, [Iterable<Map<String, dynamic>>? expenses, Iterable<Map<String, dynamic>>? documents]) {
    _products = [for (final j in products) Product.fromJson(j)];
    _claims = [for (final j in claims) Claim.fromJson(j)];
    if (expenses != null) _expenses = [for (final j in expenses) Expense.fromJson(j)];
    if (documents != null) _docs = [for (final j in documents) OfficialDoc.fromJson(j)];
    _setDemo(false);
    _saveDocs();
    _saveProducts();
    _saveClaims();
    _saveExpenses();
    notifyListeners();
  }

  /// بيانات النسخة الاحتياطية (بدون الصور).
  Map<String, dynamic> backupData() => {
        'user': {'name': userName, if (budget != null) 'budget': budget},
        'products': [for (final x in _products) x.toJson()],
        'claims': [for (final x in _claims) x.toJson()],
        'expenses': [for (final x in _expenses) x.toJson()],
        'documents': [for (final x in _docs) x.toJson()],
      };

  /// مسارات كل الصور المرفقة (فواتير، بطاقات ضمان، صور الأعطال).
  Set<String> attachmentPaths() => {
        for (final p in _products) ...[if (p.invoiceImage != null) p.invoiceImage!, if (p.warrantyImage != null) p.warrantyImage!],
        for (final c in _claims) ...c.images,
      };

  /// يستبدل البيانات الحالية بالنسخة. [fix] يعدّل مسار كل صورة لمكانها الجديد.
  int restoreBackup(Map<String, dynamic> j, String? Function(Object?) fix) {
    final products = [
      for (final e in j['products'] as List)
        Product.fromJson({...(e as Map).cast<String, dynamic>(), 'invoiceImage': fix(e['invoiceImage']), 'warrantyImage': fix(e['warrantyImage'])}),
    ];
    final claims = [
      for (final e in (j['claims'] as List? ?? const []))
        Claim.fromJson({...(e as Map).cast<String, dynamic>(), 'images': [for (final i in (e['images'] as List? ?? const [])) if (fix(i) case final path?) path]}),
    ];
    final expenses = [for (final e in (j['expenses'] as List? ?? const [])) Expense.fromJson((e as Map).cast<String, dynamic>())];
    // نسخة قديمة بدون وثائق: وثائقه الحالية تبقى
    final documents = j['documents'] == null ? _docs : [for (final d in j['documents'] as List) OfficialDoc.fromJson((d as Map).cast<String, dynamic>())];
    // كل القوائم انبنت بدون خطأ: الحين بس نبدّل بيانات المستخدم (قبل، ملف خربان كان يبدّل نصها ويوقف)
    final images = attachmentPaths();
    _touch(allKeys);
    _products = products;
    _claims = claims;
    _expenses = expenses;
    _docs = documents;
    _touch(allKeys);
    _saveDocs();
    _setDemo(false);
    if ((j['user'] as Map?)?['budget'] case final num b) setBudget(b.toDouble());
    final name = (j['user'] as Map?)?['name'];
    final clean = name is String ? cleanShort(name, max: TextLimits.name) : '';
    if (clean.isNotEmpty && (userName.isEmpty || userName == 'ضيف')) {
      userName = clean;
      _touch(const ['n']);
    }
    _saveProducts();
    _saveClaims();
    _saveExpenses();
    _saveUser();
    _dropImages(images);
    notifyListeners();
    return products.length;
  }

  List<Product> get newestFirst => [..._products]..sort((a, b) => b.purchased.compareTo(a.purchased));
  List<Product> get recent => newestFirst.take(3).toList();
  List<Product> withStatus(WarrantyStatus s) => _products.where((p) => p.status == s).toList();
  List<Product> get expiringSoon => withStatus(WarrantyStatus.expiring)..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
  int count(WarrantyStatus s) => _products.where((p) => p.status == s).length;
  int get underWarranty => _products.where((p) => p.status != WarrantyStatus.expired).length;
  double get underWarrantyValue => _products.where((p) => p.status != WarrantyStatus.expired).fold(0.0, (s, p) => s + p.price);

  // ─────────────────────────────── الإحصائيات ───────────────────────────────

  List<int> get years {
    final ys = {today.year, for (final p in _products) p.purchased.year}.toList()..sort((a, b) => b.compareTo(a));
    return ys;
  }

  Iterable<Product> inYear(int y) => _products.where((p) => p.purchased.year == y);
  Iterable<Product> inMonth(int y, int m) => _products.where((p) => p.purchased.year == y && p.purchased.month == m);
  double totalYear(int y) => inYear(y).fold(0.0, (s, p) => s + p.price);
  double totalMonth(int y, int m) => inMonth(y, m).fold(0.0, (s, p) => s + p.price);
  List<double> monthly(int y) => [for (var m = 1; m <= 12; m++) totalMonth(y, m)];

  /// الفئات مرتبة من الأكبر، وكل ما بعد الثالثة يُجمع في «أخرى».
  List<(String, double, Color)> categoryShare(Iterable<Product> items) {
    final total = items.fold(0.0, (s, p) => s + p.price);
    if (total == 0) return const [];
    final m = <String, double>{};
    for (final p in items) {
      m[p.category] = (m[p.category] ?? 0) + p.price;
    }
    final sorted = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final out = <(String, double, Color)>[];
    var other = 0.0;
    for (var i = 0; i < sorted.length; i++) {
      final e = sorted[i];
      if (i < 3 && e.key != 'أخرى') {
        out.add((e.key, e.value / total, categoryColor(e.key)));
      } else {
        other += e.value;
      }
    }
    if (other > 0) out.add(('أخرى', other / total, AppColors.chartCoral));
    return out;
  }

  /// المصاريف مجمّعة (حسب الفئة أو المتجر): من الأكبر، ومع عدد الفواتير ونسبة كل وحدة.
  List<SpendRow> spendBy(Iterable<Product> items, String Function(Product) key) {
    final total = items.fold(0.0, (s, p) => s + p.price);
    final sums = <String, double>{};
    final counts = <String, int>{};
    for (final p in items) {
      final k = key(p).trim().isEmpty ? 'غير محدد' : key(p).trim();
      sums[k] = (sums[k] ?? 0) + p.price;
      counts[k] = (counts[k] ?? 0) + 1;
    }
    final rows = [for (final e in sums.entries) (name: e.key, total: e.value, count: counts[e.key]!, share: total > 0 ? e.value / total : 0.0)];
    rows.sort((a, b) {
      final c = b.total.compareTo(a.total);
      return c != 0 ? c : b.count.compareTo(a.count);
    });
    return rows;
  }

  List<SpendRow> byCategory(Iterable<Product> items) => spendBy(items, (p) => p.category);
  List<SpendRow> byStore(Iterable<Product> items) => spendBy(items, (p) => p.store);

  /// متوسط الصرف الشهري في السنة (للأشهر اللي مرت بس في السنة الحالية).
  double monthlyAverage(int y) {
    final months = y == today.year ? today.month : 12;
    return totalYear(y) / months;
  }

  // ─────────────────────────────── طلبات الضمان ───────────────────────────────

  Claim? claimById(String id) {
    for (final c in _claims) {
      if (c.id == id) return c;
    }
    return null;
  }

  Claim? openClaimFor(String productId) {
    for (final c in _claims.reversed) {
      if (c.productId == productId && !c.done) return c;
    }
    return null;
  }

  int get openClaims => _claims.where((c) => !c.done).length;

  void addClaim(Claim c) {
    _setDemo(false);
    _touch(['c:${c.id}']);
    _claims.add(c);
    _saveClaims();
    notifyListeners();
  }

  /// صورة الفاتورة أو الضمان (بعد ما تنزل من الحساب على جوال جديد). مو تعديل من المستخدم.
  void setProductImages(String id, {String? invoice, String? warranty}) {
    final i = _products.indexWhere((p) => p.id == id);
    if (i < 0) return;
    _products[i] = _products[i].copyWith(invoiceImage: invoice, warrantyImage: warranty);
    _saveProducts();
    notifyListeners();
  }

  /// صور طلب الصيانة (بعد ما تنزل من الحساب على جوال جديد).
  void setClaimImages(String id, List<String> images) {
    final i = _claims.indexWhere((c) => c.id == id);
    if (i < 0) return;
    _claims[i] = _claims[i].withImages(images);
    _saveClaims();
    notifyListeners();
  }

  void advanceClaim(String id) {
    _setDemo(false);
    final i = _claims.indexWhere((c) => c.id == id);
    if (i < 0 || _claims[i].done) return;
    _touch(['c:$id']);
    _claims[i] = _claims[i].withStage(_claims[i].stage + 1);
    _saveClaims();
    notifyListeners();
  }

  // ─────────────────────────────── المصاريف (رسائل البنك) ───────────────────────────────

  Iterable<Expense> expensesIn(int y, [int? m]) => _expenses.where((e) => e.date.year == y && (m == null || e.date.month == m));

  void addExpense(Expense e) {
    _setDemo(false);
    _touch(['e:${e.id}']);
    _expenses.add(e);
    _saveExpenses();
    _alertBudget();
    notifyListeners();
  }

  void updateExpense(Expense e) {
    final i = _expenses.indexWhere((x) => x.id == e.id);
    if (i < 0) return;
    _touch(['e:${e.id}']);
    _expenses[i] = e;
    _saveExpenses();
    _alertBudget();
    notifyListeners();
  }

  void removeExpense(String id) {
    _touch(['e:$id']);
    _expenses.removeWhere((x) => x.id == id);
    _saveExpenses();
    notifyListeners();
  }

  // ─── الاشتراكات ───

  /// محلات قال المستخدم إنها مو اشتراك. على الجوال بس.
  static const _notSubsKey = 'notSubscriptions';
  Set<String> _notSubs = {};

  List<Subscription> get subscriptions => Subscriptions.detect(_expenses, hidden: _notSubs);

  void hideSubscription(String key) {
    _notSubs = {..._notSubs, key};
    _prefs?.setStringList(_notSubsKey, _notSubs.toList());
    notifyListeners();
  }

  // ─── مواعيد الوثائق ───

  /// يضيف وثيقة، أو يعدّلها لو رقمها موجود.
  void saveDoc(OfficialDoc d) {
    _setDemo(false);
    _touch(['d:${d.id}']);
    _docs = [for (final x in _docs) if (x.id != d.id) x, d];
    _saveDocs();
    notifyListeners();
  }

  void removeDoc(String id) {
    _touch(['d:$id']);
    _docs = [for (final x in _docs) if (x.id != id) x];
    _saveDocs();
    notifyListeners();
  }

  // ─── الميزانية الشهرية ───

  static const _budgetKey = 'budget', _budgetSeenKey = 'budgetSeen';

  /// ميزانية الشهر للمصاريف اليومية (null = ما حددها). تنحفظ في حسابه.
  double? budget;

  static bool validBudget(Object? v) => v is num && v.isFinite && v > 0 && v <= Expense.maxAmount;

  void setBudget(double? v, {bool fromCloud = false}) {
    if (v != null && !validBudget(v)) return;
    if (v == budget) return;
    budget = v;
    if (!fromCloud) _touch(const ['b']);
    v == null ? _prefs?.remove(_budgetKey) : _prefs?.setDouble(_budgetKey, v);
    // يشوف وضعه قدامه الحين: ننبهه على الحد الجاي بس
    _prefs?.setString(_budgetSeenKey, '$_monthId:$budgetLevel');
    notifyListeners();
  }

  static String get _monthId => '${today.year}-${today.month}';
  double get monthSpent => expensesIn(today.year, today.month).fold(0.0, (s, e) => s + e.amount);

  /// كم صرف من الميزانية (1.0 = كلها)، أو null بدون ميزانية.
  double? get budgetUsed => budget == null ? null : monthSpent / budget!;

  /// الحد اللي وصله هذا الشهر: 0 أو 80 أو 100.
  int get budgetLevel => switch (budgetUsed) { null => 0, >= 1 => 100, >= 0.8 => 80, _ => 0 };

  /// وصل حد جديد هذا الشهر؟ تنبيه واحد لكل حد.
  void _alertBudget() {
    final level = budgetLevel;
    if (level == 0) return;
    final seen = (_prefs?.getString(_budgetSeenKey) ?? '').split(':');
    if (seen.first == _monthId && (int.tryParse(seen.last) ?? 0) >= level) return;
    _prefs?.setString(_budgetSeenKey, '$_monthId:$level');
    Reminders.onBudget(level, monthSpent, budget!);
  }

  /// يسجّل رسالة بنك كمصروف (بعد ما تنقرا وتتصنف). يرجّع المصروف، أو سبب التجاهل.
  /// نفس العملية مرتين (نفس المبلغ والمحل والدقيقة) ما تتكرر.
  (Expense?, SmsSkip?) addFromSms(String text, {DateTime? received}) {
    final (r, skip) = BankSms.parse(text, received: received);
    if (r == null) return (null, skip);
    final dup = _expenses.any((e) => e.amount == r.amount && e.merchant == r.merchant && e.date.difference(r.date).inMinutes.abs() < 2);
    if (dup) return (null, SmsSkip.duplicate);
    final e = Expense(id: newId(), amount: r.amount, merchant: r.merchant, category: ExpenseCategorizer.categorize(r.merchant, history: _expenses), date: r.date);
    addExpense(e);
    return (e, null);
  }

  /// مصاريف سألناه عن ضمانها وخلص (حفظه أو قال لا). على الجوال بس.
  static const _hintsKey = 'hintsDone';
  Set<String> _hintsDone = {};

  /// أحدث شراء من محل أجهزة أو أثاث ما انحفظ ضمانه للحين، أو null.
  Expense? get warrantyHint {
    final now = DateTime.now();
    for (final e in expenses) {
      if (now.difference(e.date) > WarrantyHint.maxAge) break; // مرتبة من الأحدث
      if (_hintsDone.contains(e.id) || !WarrantyHint.worth(e)) continue;
      // صوّر الفاتورة أو مسحها بنفسه
      if (_products.any((p) => (p.price - e.amount).abs() < 0.01 && p.purchased.difference(e.date).inDays.abs() <= 2)) continue;
      return e;
    }
    return null;
  }

  void dismissHint(String expenseId) {
    final here = {for (final e in _expenses) e.id};
    _hintsDone = {for (final id in _hintsDone) if (here.contains(id)) id, expenseId};
    _prefs?.setStringList(_hintsKey, _hintsDone.toList());
    notifyListeners();
  }

  /// التسجيل التلقائي على أندرويد: المستخدم وافق وشغّله؟ (BankSmsReceiver.kt يقرا نفس القيمة)
  bool autoSms = false;

  Future<void> setAutoSms(bool on) async {
    autoSms = on;
    await _prefs?.setBool(BankInbox.autoKey, on);
    notifyListeners();
  }

  /// آخر استيراد من صندوق رسائل البنك (للشاشة): كم انسجل وكم تجاهلنا.
  (int, int)? lastInbox;

  /// يقرا رسائل البنك اللي وصلت من «الاختصارات» أو المشاركة وهو مقفل، ويسجّلها، ويمسحها.
  Future<(int, int)> processBankInbox() async {
    final p = _prefs;
    if (p == null) return (0, 0);
    await p.reload(); // الرسائل تنكتب من خارج Flutter (Swift / Kotlin)
    final raw = p.getString(BankInbox.key);
    final msgs = BankInbox.decode(raw);
    if (msgs.isEmpty) {
      if (raw != null) await p.remove(BankInbox.key);
      return (0, 0);
    }
    var added = 0, skipped = 0;
    for (final (text, at) in msgs) {
      try {
        final (e, _) = addFromSms(text, received: at);
        e == null ? skipped++ : added++;
      } catch (_) {
        skipped++; // رسالة غريبة ما توقف الباقي ولا ترجع كل مرة ينفتح التطبيق
      }
    }
    // لو وصلت رسالة جديدة وإحنا نقرا، نخليها للمرة الجاية
    await p.reload();
    final rest = BankInbox.rest(p.getString(BankInbox.key), msgs.length);
    if (rest != null) {
      await p.setString(BankInbox.key, rest);
    } else {
      await p.remove(BankInbox.key);
    }
    lastInbox = (added, skipped);
    notifyListeners();
    return (added, skipped);
  }

  // ─────────────────────────────── الإشعارات ───────────────────────────────

  List<AppNotice> get notices {
    final t = today;
    final out = <AppNotice>[];
    for (final p in expiringSoon) {
      out.add(AppNotice(
        id: 'exp-${p.id}-${p.daysLeft <= 7 ? 7 : 30}',
        kind: NoticeKind.warranty,
        icon: Icons.schedule_rounded,
        tone: Tone.warning,
        title: tr('ضمان ${p.name} ينتهي بعد ${daysWord(p.daysLeft)}', '${p.name}: warranty ends in ${daysWord(p.daysLeft)}'),
        body: tr('${p.store} — راجع الجهاز واطلب الصيانة قبل ${fmtDate(p.ends)}.', '${p.store} — check the device and request any repair before ${fmtDate(p.ends)}.'),
        time: t.add(const Duration(hours: 9)),
        productId: p.id,
      ));
    }
    for (final d in docs) {
      if (d.status == WarrantyStatus.active) break; // مرتبة من الأقرب
      final gone = d.daysLeft < 0, kind = label(d.kind);
      out.add(AppNotice(
        id: 'doc-${d.id}-${fmtDateShort(d.expires)}-${gone ? 0 : d.daysLeft <= 7 ? 7 : 30}',
        kind: NoticeKind.document,
        icon: d.icon,
        tone: gone ? Tone.danger : Tone.warning,
        title: gone ? tr('$kind: انتهى موعدها', '$kind has expired') : Reminders.docTitle(d, d.daysLeft),
        body: gone ? tr('التاريخ كان ${fmtDate(d.expires)}. جددتها؟ حدّث موعدها.', 'It expired on ${fmtDate(d.expires)}. Renewed it? Update the date.') : tr('جددها قبل ${fmtDate(d.expires)}.', 'Renew it before ${fmtDate(d.expires)}.'),
        time: t.add(const Duration(hours: 9)),
      ));
    }
    for (final p in _products) {
      final r = p.returnDaysLeft;
      if (r == null) continue;
      out.add(AppNotice(
        id: 'ret-${p.id}-$r',
        kind: NoticeKind.warranty,
        icon: Icons.assignment_return_rounded,
        tone: Tone.indigo,
        title: tr('باقي ${daysWord(r)} على مهلة الاسترجاع', '${daysWord(r)} left to return it'),
        body: tr('${p.name} · ${p.store} — إذا ما ناسبك تقدر ترجعه قبل ${fmtDateShort(t.add(Duration(days: r)))}.', '${p.name} · ${p.store} — if it’s not right for you, return it before ${fmtDateShort(t.add(Duration(days: r)))}.'),
        time: t.add(const Duration(hours: 10, minutes: 30)),
        productId: p.id,
      ));
    }
    for (final p in _products) {
      if (t.difference(dateOnly(p.addedAt)).inDays > 7) continue;
      out.add(AppNotice(
        id: 'add-${p.id}',
        kind: NoticeKind.invoice,
        icon: Icons.receipt_long_rounded,
        tone: Tone.primary,
        title: tr('تم حفظ فاتورة جديدة', 'New invoice saved'),
        body: tr('${p.name} · ${fmt(p.price)} ر.س — الضمان ${monthsWord(p.warrantyMonths)} حتى ${fmtMonth(p.ends)}.', '${p.name} · ${fmt(p.price)} SAR — ${monthsWord(p.warrantyMonths)} warranty until ${fmtMonth(p.ends)}.'),
        time: p.addedAt,
        productId: p.id,
      ));
    }
    for (final c in _claims) {
      final p = byId(c.productId);
      out.add(AppNotice(
        id: 'claim-${c.id}-${c.stage}',
        kind: NoticeKind.claim,
        icon: c.done ? Icons.build_circle_rounded : Icons.send_rounded,
        tone: c.done ? Tone.primary : Tone.sky,
        title: c.done ? tr('تم إصلاح ${p?.name ?? 'الجهاز'}', '${p?.name ?? 'Your device'} is fixed') : tr('طلب الصيانة: ${claimStages[c.stage]}', 'Repair request: ${claimStages[c.stage]}'),
        body: tr('رقم الطلب ${c.number} · ${p?.store ?? ''}', 'Request no. ${c.number} · ${p?.store ?? ''}'),
        time: c.createdAt,
        claimId: c.id,
      ));
    }
    if (budgetLevel case final level when level > 0) {
      final month = monthNames[t.month - 1], left = budget! - monthSpent;
      out.add(AppNotice(
        id: 'bud-$_monthId-$level',
        kind: NoticeKind.budget,
        icon: Icons.account_balance_wallet_rounded,
        tone: level == 100 ? Tone.danger : Tone.warning,
        title: Reminders.budgetTitle(level),
        body: tr('صرفت ${fmt(monthSpent)} من ${fmt(budget!)} ر.س في $month', 'You’ve spent ${fmt(monthSpent)} of ${fmt(budget!)} SAR in $month') +
            (left > 0 ? tr('، وباقي ${fmt(left)}.', ', with ${fmt(left)} left.') : tr('، زيادة ${fmt(-left)}.', ', ${fmt(-left)} over.')),
        time: expensesIn(t.year, t.month).map((e) => e.date).reduce((a, b) => a.isAfter(b) ? a : b),
      ));
    }
    final last = DateTime(t.year, t.month - 1);
    final lastTotal = totalMonth(last.year, last.month);
    if (lastTotal > 0) {
      final before = DateTime(t.year, t.month - 2);
      final beforeTotal = totalMonth(before.year, before.month);
      final diff = beforeTotal > 0 ? ((lastTotal - beforeTotal) / beforeTotal * 100).round() : null;
      out.add(AppNotice(
        id: 'rep-${last.year}-${last.month}',
        kind: NoticeKind.report,
        icon: Icons.insights_rounded,
        tone: Tone.sky,
        title: tr('تقرير ${monthNames[last.month - 1]} جاهز', 'Your ${monthNames[last.month - 1]} report is ready'),
        body: tr('صرفت ${fmt(lastTotal)} ر.س في ${monthNames[last.month - 1]}', 'You spent ${fmt(lastTotal)} SAR in ${monthNames[last.month - 1]}') +
            (diff == null ? '.' : diff < 0 ? tr('، أقل بـ ${-diff}% من ${monthNames[before.month - 1]}.', ', ${-diff}% less than ${monthNames[before.month - 1]}.') : tr('، أكثر بـ $diff% من ${monthNames[before.month - 1]}.', ', $diff% more than ${monthNames[before.month - 1]}.')),
        time: DateTime(t.year, t.month, 1, 8),
      ));
    }
    out.sort((a, b) => b.time.compareTo(a.time));
    return out;
  }

  bool isRead(AppNotice n) => _read.contains(n.id);
  int get unreadCount => notices.where((n) => !_read.contains(n.id)).length;

  void markRead(Iterable<AppNotice> ns) {
    _read.addAll(ns.map((n) => n.id));
    _prefs?.setStringList('read', _read.toList());
    notifyListeners();
  }
}
