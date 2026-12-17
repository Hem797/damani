import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'device.dart';
import 'lang.dart';

/// يحوّل بطاقة على الشاشة (داخل RepaintBoundary) لصورة ويفتح المشاركة.
class ShareCard {
  ShareCard._();

  /// PNG بدقة ×3 عشان تطلع واضحة.
  static Future<Uint8List> capture(GlobalKey key) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// [name] اسم الملف بدون الامتداد.
  static Future<void> share(BuildContext context, GlobalKey card, {required String name, String? text}) async {
    try {
      final bytes = await capture(card);
      if (!context.mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      XFile file;
      if (kIsWeb) {
        file = XFile.fromData(bytes, mimeType: 'image/png', name: '$name.png');
      } else {
        final tmp = await getTemporaryDirectory();
        final f = File('${tmp.path}/$name-${DateTime.now().millisecondsSinceEpoch}.png');
        await f.writeAsBytes(bytes, flush: true);
        file = XFile(f.path, mimeType: 'image/png');
      }
      await SharePlus.instance.share(ShareParams(files: [file], text: text, sharePositionOrigin: origin));
    } catch (e) {
      debugPrint('ShareCard failed: ${e.runtimeType}');
      if (context.mounted) Device.toast(context, tr('ما قدرنا نجهز الصورة، جرّب مرة ثانية', 'We couldn’t create the image. Please try again.'), icon: Icons.error_outline_rounded);
    } finally {
      await Device.cleanTemp();
    }
  }
}
