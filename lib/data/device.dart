import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import 'auto_sms.dart';
import 'image_backup.dart';
import 'lang.dart';
import 'photo_clean.dart';

/// معلومات التطبيق للدعم والخصوصية (نفسها اللي في صفحة المتجر).
class AppInfo {
  AppInfo._();
  static const supportEmail = ''; // اكتب إيميل الدعم هنا قبل النشر
  static const supportUrl = 'https://github.com/Hem797/damani/issues';
  static const privacyUrl = 'https://github.com/Hem797/damani/blob/main/PRIVACY.md';
}

/// أدوات الجهاز: الصور، فتح واتساب والبريد، والنسخ.
class Device {
  Device._();

  static final _picker = ImagePicker();

  /// المستخدم رافض إذن الكاميرا أو الصور: نقول له وش يسوي بدل ما يضغط الزر وما يصير شي (يتحدد في main.dart).
  static void Function(bool camera)? onAccessDenied;

  /// يختار صورة من الكاميرا أو المعرض ويحفظ نسخة داخل ملفات التطبيق، بدون موقع التصوير ولا بيانات الجوال.
  static Future<String?> pickImage(ImageSource source) async {
    try {
      // requestFullMetadata: false = ما نطلب إذن كل الصور
      final x = await _picker.pickImage(source: source, maxWidth: 1800, imageQuality: 82, requestFullMetadata: false);
      if (x == null) return null;
      if (kIsWeb) return x.path; // في المتصفح نستخدم الرابط المؤقت
      final dest = await savePhoto(await x.readAsBytes());
      await cleanTemp(); // منتقي الصور يخلي نسخته الأصلية (ومعها الموقع) في الملفات المؤقتة
      return dest;
    } catch (e) {
      if (e is PlatformException && e.code.contains('access_denied')) onAccessDenied?.call(source == ImageSource.camera);
      debugPrint('Device.pickImage failed: ${e.runtimeType}');
      return null;
    }
  }

  /// يحفظ الصورة في مجلد التطبيق بعد ما يشيل بياناتها المخفية. الاسم والنوع منا، مو من اسم الملف الأصلي.
  @visibleForTesting
  static Future<String> savePhoto(Uint8List bytes) async {
    final dir = await ImageFiles.attachmentsDir();
    final clean = PhotoClean.clean(bytes);
    final dest = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.${PhotoClean.extensionOf(clean) ?? 'jpg'}';
    await File(dest).writeAsBytes(clean, flush: true);
    return dest;
  }

  /// يمسح صور مرفقة ما عاد لها استخدام. بس اللي داخل مجلد صور التطبيق.
  static void deleteAttachments(Iterable<String> paths) {
    if (kIsWeb) return;
    for (final p in paths) {
      if (!RegExp(r'/attachments/[^/]+$').hasMatch(p) || p.contains('..')) continue;
      try {
        final f = File(p);
        if (f.existsSync()) f.deleteSync();
      } catch (e) {
        debugPrint('Device.deleteAttachments failed: ${e.runtimeType}');
      }
    }
  }

  /// أماكن الملفات المؤقتة الخاصة بالتطبيق: مجلد الكاش، ومعه tmp على الآيفون (منتقي الصور والملفات يكتبون فيه).
  /// على غير الجوال ما نمسح شي: المجلد المؤقت هناك مشترك مع كل البرامج. (الاختبارات تبدله بمجلد لها)
  @visibleForTesting
  static Future<List<Directory>> Function() tempRoots = () async => kIsWeb || !(Platform.isAndroid || Platform.isIOS)
      ? const []
      : [
          await getTemporaryDirectory(),
          if (Platform.isIOS) Directory('${(await getApplicationDocumentsDirectory()).parent.path}/tmp'),
        ];

  /// ملف مؤقت فيه بيانات المستخدم؟ نسخة احتياطية أو صفحة بيع (damani-)، أو صورة، أو أي ملف نسخه منتقي الملفات.
  static final _privateTemp = RegExp(r'(/damani-[^/]*|\.(jpe?g|png|heic|heif|webp|gif)|/(flutter_)?file_picker/.+)$', caseSensitive: false);

  /// يمسح الملفات المؤقتة اللي فيها بيانات المستخدم. [all] = حتى الملف اللي انشارك قبل شوي
  /// (التطبيق الثاني ممكن لسا يقراه، فما نمسحه إلا بعد ساعة أو عند الخروج).
  static Future<void> cleanTemp({bool all = false}) async {
    try {
      final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
      for (final root in await tempRoots()) {
        if (!root.existsSync()) continue;
        for (final f in root.listSync(recursive: true, followLinks: false).whereType<File>()) {
          if (!_privateTemp.hasMatch(f.path)) continue;
          if (!all && f.path.contains('/share_plus/') && f.lastModifiedSync().isAfter(hourAgo)) continue;
          try {
            f.deleteSync();
          } catch (_) {} // ملف مستخدم الحين: ينمسح المرة الجاية
        }
      }
    } catch (e) {
      debugPrint('Device.cleanTemp failed: ${e.runtimeType}');
    }
  }

  /// يمسح صور التطبيق وكل الملفات المؤقتة اللي فيها بيانات المستخدم (عند تسجيل الخروج أو حذف الحساب).
  static Future<void> wipeLocalFiles() async {
    if (kIsWeb) return;
    try {
      final photos = await ImageFiles.attachmentsDir();
      if (photos.existsSync()) await photos.delete(recursive: true);
    } catch (e) {
      debugPrint('Device.wipeLocalFiles failed: ${e.runtimeType}');
    }
    await cleanTemp(all: true);
  }

  /// قائمة اختيار: الكاميرا أو المعرض.
  static Future<String?> pickImageWithSheet(BuildContext context, {String? title}) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 12),
            Text(title ?? tr('إضافة صورة', 'Add photo'), style: AppText.h3),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.photo_camera_outlined, color: AppColors.primary600),
              title: Text(tr('التقاط بالكاميرا', 'Take a photo'), style: AppText.bodyMedium),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.photo_library_outlined, color: AppColors.primary600),
              title: Text(tr('اختيار من المعرض', 'Choose from photos'), style: AppText.bodyMedium),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ]),
        ),
      ),
    );
    if (source == null) return null;
    return pickImage(source);
  }

  static Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> whatsapp(String text) => _open(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'));

  static Future<bool> email({required String subject, required String body, String to = ''}) =>
      _open(Uri(scheme: 'mailto', path: to, query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}'));

  static Future<bool> link(String url) => _open(Uri.parse(url));

  /// «تواصل معنا»: إيميل الدعم إذا محدد، وإلا صفحة المشروع.
  /// صفحة ضماني في إعدادات الجوال (لو المستخدم رفض إذن وغيّر رأيه).
  static Future<void> openAppSettings() async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      await AutoSms.openSettings();
      return;
    }
    try {
      await launchUrl(Uri.parse('app-settings:'));
    } catch (e) {
      debugPrint('Device.openAppSettings failed: ${e.runtimeType}');
    }
  }

  static Future<bool> support() => AppInfo.supportEmail.isNotEmpty
      ? email(to: AppInfo.supportEmail, subject: tr('ملاحظة على تطبيق ضماني', 'Feedback on the Damani app'), body: '')
      : link(AppInfo.supportUrl);

  static Future<bool> maps(String query) => _open(Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}'));

  static Future<void> copy(BuildContext context, String text, {String? message}) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, message ?? tr('تم النسخ', 'Copied'));
  }

  static void toast(BuildContext context, String message, {IconData icon = Icons.check_circle_rounded}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [Icon(icon, color: const Color(0xFF5EE6A0), size: 22), const SizedBox(width: 10), Expanded(child: Text(message))]),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      ));
  }
}

/// صورة مرفقة محفوظة (ملف على الجوال، أو رابط مؤقت في المتصفح).
class AttachmentImage extends StatelessWidget {
  const AttachmentImage(this.path, {super.key, this.fit = BoxFit.cover});
  final String path;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget broken(_, __, ___) => Container(color: AppColors.bg, child: Icon(Icons.broken_image_outlined, color: AppColors.textTertiary));
    // رابط نت في المتصفح بس: على الجوال الصورة ملف محلي دايمًا، وما نخلي مسار يخلي التطبيق يتصل بأي موقع
    if (kIsWeb) return Image.network(path, fit: fit, errorBuilder: broken);
    return Image.file(File(path), fit: fit, errorBuilder: broken);
  }
}

/// عرض الصورة بملء الشاشة مع تكبير.
void showImageViewer(BuildContext context, String path) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: InteractiveViewer(maxScale: 5, child: Center(child: AttachmentImage(path, fit: BoxFit.contain))),
      ),
    ));
