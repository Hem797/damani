import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'demo_data.dart';
import 'models.dart';
import 'text_clean.dart';

/// الميزة 5: استيراد فواتير المتاجر (نون، أمازون، جرير، إكسترا) من الإيميل.
///
/// الأمان والخصوصية:
/// - صلاحية Gmail **قراءة فقط** (gmail.readonly)، وتنطلب وقت ما يضغط المستخدم «اربط Gmail» بس.
/// - نبحث في إيميلات هالمتاجر بس (فلتر المرسل في استعلام Gmail نفسه)، وأقصى [maxEmails] إيميل.
/// - الإيميلات تنقرا وتنحلل على الجوال، وما تنحفظ ولا ترتفع لأي خادم. التوكن في الذاكرة بس.
/// - بعد الاستيراد نلغي الصلاحية (disconnect) — المرة الجاية يوافق من جديد.
/// - ولا فاتورة تنحفظ تلقائيًا: كل وحدة تفتح نموذج الفاتورة معبّى، والمستخدم يراجع ويضغط «حفظ».
class GmailConfig {
  GmailConfig._();

  /// معرّفات OAuth من Google Cloud (مشروع damani-qu). مو أسرار: معرّفات عامة لتطبيقات الجوال.
  /// iOS: عميل «iOS» لنفس Bundle ID، و Info.plist لازم فيه REVERSED_CLIENT_ID كـ URL scheme.
  static const iosClientId = '';

  /// Android: عميل «Web» (serverClientId) + عميل «Android» بالـ SHA-1 حق مفتاح التوقيع.
  static const androidServerClientId = '';

  static const scope = 'https://www.googleapis.com/auth/gmail.readonly';

  static bool get configured {
    if (kIsWeb) return false;
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => iosClientId.isNotEmpty,
      TargetPlatform.android => androidServerClientId.isNotEmpty,
      _ => false,
    };
  }
}

/// إيميل خام (بعد فك الترميز). النص محدود الطول قبل التحليل.
class EmailMessage {
  const EmailMessage({required this.id, required this.from, required this.subject, required this.body, this.date});
  final String id, from, subject, body;
  final DateTime? date;
}

/// فاتورة لقيناها في إيميل — مسودة بس، ما تنحفظ إلا لما المستخدم يأكد.
class EmailInvoice {
  const EmailInvoice({required this.messageId, required this.store, required this.date, this.name, this.orderNo, this.total});
  final String messageId, store;
  final String? name, orderNo;
  final double? total;
  final DateTime date;

  InvoiceDraft toDraft() => InvoiceDraft(store: label(store), date: date, total: total, name: name, invoiceNo: orderNo);
}

class EmailInvoiceParser {
  EmailInvoiceParser._();

  /// نطاقات المتاجر المدعومة ← اسمها في التطبيق.
  static const stores = {
    'noon.com': 'نون',
    'amazon.sa': 'أمازون',
    'amazon.com': 'أمازون',
    'amazon.ae': 'أمازون',
    'jarir.com': 'جرير',
    'jarir.sa': 'جرير',
    'extra.com': 'إكسترا',
    'extra.sa': 'إكسترا',
  };

  /// استعلام Gmail: من هالمتاجر بس، وآخر سنتين.
  static String get gmailQuery => 'from:(${stores.keys.join(' OR ')}) newer_than:2y';

  static const maxBody = 40000;

  /// المتجر من عنوان المرسل (لازم النطاق نفسه أو نطاق فرعي منه — مو بس «يحتوي»).
  /// العنوان الحقيقي هو اللي بين < > آخر شي؛ اللي قبله اسم يكتبه المرسل على كيفه: `"orders@noon.com" <x@evil.com>`.
  static String? storeOf(String from) {
    final angle = RegExp(r'<([^<>]*)>\s*$').firstMatch(from);
    final m = RegExp(r'^\s*[\w.+-]+@([\w-]+(?:\.[\w-]+)+)\s*$').firstMatch(angle?.group(1) ?? from);
    if (m == null) return null;
    final domain = m.group(1)!.toLowerCase();
    for (final e in stores.entries) {
      if (domain == e.key || domain.endsWith('.${e.key}')) return e.value;
    }
    return null;
  }

  static final _orderWords = RegExp(r'order|invoice|receipt|purchase|shipped|delivered|طلب|فاتورة|إيصال|ايصال|شراء|شحن|توصيل', caseSensitive: false);
  static final _marketing = RegExp(r'unsubscribe[^\n]{0,300}(sale|offer|deal)|عروض|خصم يصل|تخفيضات', caseSensitive: false);

  // رقم كامل (مو من نص رقم أطول)، وطوله محدود — عشان التحليل ما يبطئ على نص فيه أرقام طويلة
  static const _amount = r'(?<![0-9,.])([0-9][0-9,]{0,14}(?:\.[0-9]{1,2})?)(?![0-9])';
  static const _cur = r'(?:SAR|SR|ر\.?\s?س\.?|ريال)';
  static final _totals = [
    for (final k in const ['grand total', 'order total', 'total amount', 'amount paid', 'المبلغ الإجمالي', 'الإجمالي الكلي', 'المجموع الكلي', 'إجمالي الطلب', 'الإجمالي', 'المجموع', 'total'])
      RegExp('${RegExp.escape(k)}[^0-9\\n]{0,25}?(?:$_cur\\s*)?$_amount(?:\\s*$_cur)?', caseSensitive: false),
  ];
  static final _anyPrice = RegExp('(?:$_cur\\s*$_amount|$_amount\\s*$_cur)', caseSensitive: false);
  static final _order = RegExp(r'(?:order\s*(?:number|no\.?|id|#)?|رقم\s*الطلب|رقم\s*الفاتورة|invoice\s*(?:number|no\.?|#))\s*[:#：]?\s*#?\s*([A-Z0-9][A-Z0-9-]{4,29})', caseSensitive: false);
  static final _quoted = RegExp(r'[“"«]([^”"»]{3,120})[”"»]');

  /// يحلل الإيميل؛ يرجع null لو مو فاتورة متجر (تسويق، أو ما فيه مبلغ).
  static EmailInvoice? parse(EmailMessage m) {
    final store = storeOf(m.from);
    if (store == null) return null;
    final subject = cleanText(m.subject, max: 200);
    final body = toLatinDigits(htmlToText(m.body.length > maxBody ? m.body.substring(0, maxBody) : m.body));
    final all = '$subject\n$body';
    if (!_orderWords.hasMatch(all)) return null;
    final total = _total(body) ?? _total(toLatinDigits(subject));
    if (total == null) return null; // بدون مبلغ ما نعتبره فاتورة
    if (_marketing.hasMatch(all) && !_order.hasMatch(all)) return null;
    // أول رقم طلب فيه أرقام (مو كلمة مثل «confirmation» بعد «order»)
    final order = _order.allMatches(all).map((m) => m.group(1)!).where((o) => RegExp(r'[0-9]').hasMatch(o)).firstOrNull;
    final name = _name(subject, body);
    return EmailInvoice(
      messageId: m.id,
      store: store,
      date: safeDate(m.date ?? DateTime.now()),
      name: name == null ? null : cleanOptional(name, max: TextLimits.name),
      orderNo: order == null ? null : cleanOptional(order.toUpperCase(), max: TextLimits.invoiceNo),
      total: total,
    );
  }

  static double? _total(String text) {
    for (final r in _totals) {
      for (final m in r.allMatches(text)) {
        final v = _num(m.group(1));
        if (v != null) return v;
      }
    }
    final m = _anyPrice.firstMatch(text);
    return _num(m?.group(1) ?? m?.group(2));
  }

  static double? _num(String? s) {
    final v = double.tryParse((s ?? '').replaceAll(',', ''));
    return v == null || v <= 0 || v > DemoData.maxAmount ? null : v;
  }

  /// اسم المنتج: من النص اللي بين علامات تنصيص في العنوان (أمازون: Your order of "…")، وإلا من سطر «المنتج/Item».
  static String? _name(String subject, String body) {
    final q = _quoted.firstMatch(subject)?.group(1);
    if (q != null) return q;
    final m = RegExp(r'(?:^|\n)\s*(?:item|product|المنتج|اسم المنتج|الصنف)\s*[:：]\s*([^\n]{3,120})', caseSensitive: false).firstMatch(body);
    return m?.group(1)?.trim();
  }

  /// HTML ← نص عادي (بدون سكربتات ولا تنسيقات)، عشان نقدر ندوّر فيه.
  /// كل الأنماط لها حد و[^<>] (ما تعبر وسم ثاني): إيميل فيه آلاف الوسوم الناقصة كان يعلّق التطبيق ثواني.
  static String htmlToText(String html) {
    // وسم ما انقفل (إيميل مقصوص): كل اللي بعده داخله
    var s = html.replaceAll(RegExp(r'<(script|style|head)\b[^<>]{0,2000}>(?:[\s\S]*?</\1\s*>|[\s\S]*)', caseSensitive: false), ' ');
    s = s.replaceAll(RegExp(r'<(br|/p|/div|/tr|/li|/h[1-6])\b[^<>]{0,500}>', caseSensitive: false), '\n');
    s = s.replaceAll(RegExp(r'</t[dh]>', caseSensitive: false), ' ');
    s = s.replaceAll(RegExp(r'<[^<>]{0,2000}>'), ' ');
    s = s
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAllMapped(RegExp(r'&#(\d{1,6});'), (m) {
      final c = int.tryParse(m.group(1)!) ?? 32;
      return c > 0 && c < 0x110000 && (c < 0xD800 || c > 0xDFFF) ? String.fromCharCode(c) : ' ';
    });
    return squeeze(s.replaceAll(controlAndBidi, ' ')).trim();
  }

  /// يحلل مجموعة إيميلات: يشيل المكرر (نفس رقم الطلب) واللي فاتورته موجودة عندك من قبل.
  static List<EmailInvoice> parseAll(Iterable<EmailMessage> emails, {Iterable<Product> existing = const []}) {
    final have = {for (final p in existing) if (p.invoiceNo != null) p.invoiceNo!.toUpperCase()};
    final seen = <String>{};
    final out = <EmailInvoice>[];
    for (final e in emails) {
      final inv = parse(e);
      if (inv == null) continue;
      final key = inv.orderNo ?? '${inv.store}|${inv.total}|${dateOnly(inv.date)}';
      if (inv.orderNo != null && have.contains(inv.orderNo)) continue;
      if (!seen.add(key)) continue;
      out.add(inv);
    }
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }
}

/// مصدر الإيميلات (Gmail الحقيقي، أو وهمي في الاختبارات).
abstract class EmailSource {
  Future<List<EmailMessage>> fetch();
}

class GmailNotConfigured implements Exception {
  const GmailNotConfigured();
}

class GmailCancelled implements Exception {
  const GmailCancelled();
}

/// Gmail: دخول Google بصلاحية قراءة فقط، ونقرا إيميلات المتاجر، وبعدها نلغي الصلاحية.
class GmailSource implements EmailSource {
  GmailSource({this.maxEmails = 30});
  final int maxEmails;
  static bool _initialized = false;

  static const _api = 'https://gmail.googleapis.com/gmail/v1/users/me';

  @override
  Future<List<EmailMessage>> fetch() async {
    if (!GmailConfig.configured) throw const GmailNotConfigured();
    final gs = GoogleSignIn.instance;
    if (!_initialized) {
      await gs.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS ? GmailConfig.iosClientId : null,
        serverClientId: defaultTargetPlatform == TargetPlatform.android ? GmailConfig.androidServerClientId : null,
      );
      _initialized = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await gs.authenticate(scopeHint: const [GmailConfig.scope]);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw const GmailCancelled();
      rethrow;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final authz = await account.authorizationClient.authorizeScopes(const [GmailConfig.scope]);
      final token = authz.accessToken;
      final list = await _get(client, token, '/messages', {'q': EmailInvoiceParser.gmailQuery, 'maxResults': '$maxEmails'});
      final ids = [for (final m in (list['messages'] as List? ?? const [])) if (m is Map && m['id'] is String) m['id'] as String];
      final out = <EmailMessage>[];
      for (final id in ids.take(maxEmails)) {
        if (!RegExp(r'^[A-Za-z0-9]{1,64}$').hasMatch(id)) continue;
        out.add(_decode(id, await _get(client, token, '/messages/$id', {'format': 'full'})));
      }
      return out;
    } finally {
      client.close(force: true);
      // ما نحتفظ بأي صلاحية بعد الاستيراد
      try {
        await gs.disconnect();
      } catch (e) {
        debugPrint('Gmail.disconnect failed: ${e.runtimeType}');
      }
    }
  }

  static Future<Map<String, dynamic>> _get(HttpClient client, String token, String path, Map<String, String> query) async {
    final req = await client.getUrl(Uri.parse('$_api$path').replace(queryParameters: query)).timeout(const Duration(seconds: 20));
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token'); // التوكن في الـ header مو في الرابط
    final res = await req.close().timeout(const Duration(seconds: 30));
    final bytes = <int>[];
    await for (final chunk in res.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      if (bytes.length > 3 * 1024 * 1024) throw const HttpException('response too large');
    }
    if (res.statusCode != 200) throw HttpException('gmail ${res.statusCode}');
    return jsonDecode(utf8.decode(bytes, allowMalformed: true)) as Map<String, dynamic>;
  }

  static EmailMessage _decode(String id, Map<String, dynamic> j) {
    final payload = (j['payload'] as Map?)?.cast<String, dynamic>() ?? const {};
    String header(String name) {
      for (final h in (payload['headers'] as List? ?? const [])) {
        if (h is Map && '${h['name']}'.toLowerCase() == name) return '${h['value']}';
      }
      return '';
    }

    String? plain, html;
    void walk(Map<String, dynamic> part, int depth) {
      if (depth > 8) return;
      final mime = '${part['mimeType']}'.toLowerCase();
      final data = (part['body'] as Map?)?['data'];
      if (data is String && data.length < 4 * 1024 * 1024) {
        final text = utf8.decode(base64Url.decode(base64Url.normalize(data)), allowMalformed: true);
        if (mime == 'text/plain') plain ??= text;
        if (mime == 'text/html') html ??= text;
      }
      for (final p in (part['parts'] as List? ?? const [])) {
        if (p is Map) walk(p.cast<String, dynamic>(), depth + 1);
      }
    }

    walk(payload, 0);
    final ms = int.tryParse('${j['internalDate']}');
    return EmailMessage(
      id: id,
      from: header('from'),
      subject: header('subject'),
      body: html ?? plain ?? '',
      date: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }
}
