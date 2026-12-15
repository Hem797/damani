import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// يشيل البيانات المخفية من صور الفواتير: **موقع التصوير (GPS)**، ونوع الجوال ورقمه، ووقت التصوير، والصور المصغّرة.
///
/// ليش؟ منتقي الصور ينسخ كل بيانات EXIF (ومعها إحداثيات البيت) للصورة المصغّرة، على أندرويد والآيفون.
/// الصورة بعدها ترتفع للحساب أو تنحفظ في ملف النسخة الاحتياطية أو تنرسل، فما لازم تحمل مكان صاحبها (القاعدة 13).
///
/// نمشي على أجزاء الملف ونخلي المعروف واللازم بس (قائمة سماح)، بدون إعادة ضغط ولا مكتبة زيادة:
/// - JPEG: يبقى JFIF وملف الألوان ICC و Adobe وجداول الصورة، ومن EXIF يبقى **اتجاه الصورة** بس.
/// - PNG: تبقى أجزاء الصورة والألوان بس.
class PhotoClean {
  PhotoClean._();

  /// يرجّع الصورة بدون بياناتها المخفية. لو النوع غير معروف أو الملف مو سليم يرجّعه مثل ما هو.
  static Uint8List clean(Uint8List b) {
    try {
      if (_isJpeg(b)) return _jpeg(b);
      if (_isPng(b)) return _png(b);
    } on RangeError {
      // ملف مقطوع: نخليه مثل ما هو
    } on FormatException {
      // أجزاء الملف مو مثل ما نتوقع
    }
    return b;
  }

  /// ينظّف الملف في مكانه (يكتب جنبه وبعدين يبدّله، فما ينخرب لو انقطع). يرجّع true لو تغيّر.
  static Future<bool> cleanFile(File f) async {
    final old = await f.readAsBytes();
    final now = clean(old);
    if (listEquals(now, old)) return false; // ما انشال شي
    final part = File('${f.path}.part');
    await part.writeAsBytes(now, flush: true);
    await part.rename(f.path);
    return true;
  }

  /// نوع الصورة من محتواها (مو من اسمها)، أو null لو مو صورة نعرفها.
  static String? extensionOf(Uint8List b) {
    if (_isJpeg(b)) return 'jpg';
    if (_isPng(b)) return 'png';
    bool ascii(int at, String s) => b.length >= at + s.length && String.fromCharCodes(b, at, at + s.length) == s;
    if (ascii(0, 'RIFF') && ascii(8, 'WEBP')) return 'webp';
    if (ascii(4, 'ftyp') && const ['heic', 'heix', 'hevc', 'mif1', 'msf1'].any((x) => ascii(8, x))) return 'heic';
    return null;
  }

  static bool _isJpeg(Uint8List b) => b.length > 4 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

  static const _pngHead = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  static bool _isPng(Uint8List b) {
    if (b.length < 20) return false;
    for (var i = 0; i < 8; i++) {
      if (b[i] != _pngHead[i]) return false;
    }
    return true;
  }

  // ─────────────────────────────── JPEG ───────────────────────────────

  static Uint8List _jpeg(Uint8List b) {
    final kept = BytesBuilder(copy: false);
    var orientation = 1;
    var i = 2;
    var sawScan = false;
    while (true) {
      if (b[i] != 0xFF) throw const FormatException('marker');
      while (b[i] == 0xFF) {
        i++; // ممكن تتكرر FF قبل العلامة
      }
      final m = b[i++];
      if (m == 0xD9) break; // نهاية الصورة: اللي بعدها (صور ثانية، فيديو، بيانات الشركة) ما ناخذه
      if (m == 0x01 || (m >= 0xD0 && m <= 0xD7)) continue;
      final len = (b[i] << 8) | b[i + 1];
      if (len < 2) throw const FormatException('length');
      final end = i + len;
      if (end > b.length) throw const FormatException('cut');
      final body = Uint8List.sublistView(b, i + 2, end);
      if (m == 0xE1 && _starts(body, 'Exif\u0000\u0000')) orientation = _orientation(Uint8List.sublistView(body, 6)) ?? orientation;
      if (_keepJpeg(m, body)) kept.add([0xFF, m, ...Uint8List.sublistView(b, i, end)]);
      i = end;
      if (m != 0xDA) continue;
      // بعد رأس المسح (SOS) تجي بيانات الصورة المضغوطة لين أول علامة حقيقية
      sawScan = true;
      final start = i;
      while (!(b[i] == 0xFF && b[i + 1] != 0x00 && b[i + 1] != 0xFF && !(b[i + 1] >= 0xD0 && b[i + 1] <= 0xD7))) {
        i++;
        if (i + 1 >= b.length) throw const FormatException('no end');
      }
      kept.add(Uint8List.sublistView(b, start, i));
    }
    if (!sawScan) throw const FormatException('no scan');
    final out = BytesBuilder(copy: false)..add(const [0xFF, 0xD8]);
    final rest = kept.takeBytes();
    // JFIF (لو موجود) لازم يكون أول جزء، وبعده اتجاه الصورة
    final jfif = rest.length > 4 && rest[1] == 0xE0 ? 2 + ((rest[2] << 8) | rest[3]) : 0;
    out.add(Uint8List.sublistView(rest, 0, jfif));
    if (orientation > 1) out.add(_orientationOnly(orientation));
    out
      ..add(Uint8List.sublistView(rest, jfif))
      ..add(const [0xFF, 0xD9]);
    return out.takeBytes();
  }

  static bool _starts(Uint8List b, String s) {
    if (b.length < s.length) return false;
    for (var i = 0; i < s.length; i++) {
      if (b[i] != s.codeUnitAt(i)) return false;
    }
    return true;
  }

  static bool _keepJpeg(int m, Uint8List body) {
    if (m == 0xE0) return _starts(body, 'JFIF\u0000'); // مو JFXX (فيه صورة مصغّرة)
    if (m == 0xE2) return _starts(body, 'ICC_PROFILE\u0000'); // الألوان بس (مو MPF)
    if (m == 0xEE) return _starts(body, 'Adobe');
    if (m >= 0xE0 && m <= 0xEF) return false; // EXIF و XMP و IPTC وبيانات الشركات
    return m != 0xFE; // تعليق
  }

  /// اتجاه الصورة (2–8) من EXIF، أو null.
  static int? _orientation(Uint8List t) {
    if (t.length < 14) return null;
    final d = ByteData.sublistView(t);
    final e = t[0] == 0x49 && t[1] == 0x49 ? Endian.little : Endian.big;
    if (d.getUint16(2, e) != 42) return null;
    final ifd = d.getUint32(4, e);
    if (ifd + 2 > t.length) return null;
    final n = d.getUint16(ifd, e);
    for (var k = 0; k < n; k++) {
      final at = ifd + 2 + k * 12;
      if (at + 12 > t.length) return null;
      if (d.getUint16(at, e) != 0x0112) continue;
      final v = d.getUint16(at + 8, e);
      return v >= 2 && v <= 8 ? v : null;
    }
    return null;
  }

  /// EXIF فيه الاتجاه وبس (بدونه الصورة تطلع مقلوبة).
  static List<int> _orientationOnly(int v) => [
        0xFF, 0xE1, 0x00, 0x22, // الطول 34
        0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // Exif
        0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, // TIFF
        0x00, 0x01, // حقل واحد
        0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, v, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00,
      ];

  // ─────────────────────────────── PNG ───────────────────────────────

  static const _pngKeep = {'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'gAMA', 'cHRM', 'sRGB', 'iCCP', 'sBIT', 'pHYs', 'bKGD'};

  static Uint8List _png(Uint8List b) {
    final out = BytesBuilder(copy: false)..add(_pngHead);
    final d = ByteData.sublistView(b);
    var i = 8;
    while (true) {
      final len = d.getUint32(i);
      final type = String.fromCharCodes(b, i + 4, i + 8);
      final end = i + 12 + len;
      if (end > b.length) throw const FormatException('cut');
      if (_pngKeep.contains(type)) out.add(Uint8List.sublistView(b, i, end));
      i = end;
      if (type == 'IEND') break;
    }
    return out.takeBytes();
  }
}
