import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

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

  /// يختار صورة من الكاميرا أو المعرض ويحفظ نسخة داخل ملفات التطبيق.
  static Future<String?> pickImage(ImageSource source) async {
    try {
      final x = await _picker.pickImage(source: source, maxWidth: 1800, imageQuality: 82);
      if (x == null) return null;
      if (kIsWeb) return x.path; // في المتصفح نستخدم الرابط المؤقت
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/attachments');
      if (!folder.existsSync()) folder.createSync(recursive: true);
      final ext = x.path.contains('.') ? x.path.split('.').last : 'jpg';
      final dest = '${folder.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await File(x.path).copy(dest);
      return dest;
    } catch (_) {
      return null;
    }
  }

  /// يمسح صور التطبيق وملفات النسخ الاحتياطية المؤقتة من الجوال (عند تسجيل الخروج أو حذف الحساب).
  static Future<void> wipeLocalFiles() async {
    if (kIsWeb) return;
    try {
      final docs = Directory('${(await getApplicationDocumentsDirectory()).path}/attachments');
      if (docs.existsSync()) await docs.delete(recursive: true);
      final tmp = await getTemporaryDirectory();
      for (final f in tmp.listSync().whereType<File>()) {
        final n = f.uri.pathSegments.last;
        if (n.startsWith('damani-backup-') || n.startsWith('damani-sale-')) await f.delete();
      }
    } catch (e) {
      debugPrint('Device.wipeLocalFiles failed: ${e.runtimeType}');
    }
  }

  /// قائمة اختيار: الكاميرا أو المعرض.
  static Future<String?> pickImageWithSheet(BuildContext context, {String title = 'إضافة صورة'}) async {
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
            Text(title, style: AppText.h3),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.photo_camera_outlined, color: AppColors.primary600),
              title: Text('التقاط بالكاميرا', style: AppText.bodyMedium),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.photo_library_outlined, color: AppColors.primary600),
              title: Text('اختيار من المعرض', style: AppText.bodyMedium),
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
  static Future<bool> support() => AppInfo.supportEmail.isNotEmpty
      ? email(to: AppInfo.supportEmail, subject: 'ملاحظة على تطبيق ضماني', body: '')
      : link(AppInfo.supportUrl);

  static Future<bool> maps(String query) => _open(Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}'));

  static Future<void> copy(BuildContext context, String text, {String message = 'تم النسخ'}) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, message);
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
    if (kIsWeb || path.startsWith('http') || path.startsWith('blob:')) return Image.network(path, fit: fit, errorBuilder: broken);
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
