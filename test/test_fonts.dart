// يحمّل خط التطبيق الحقيقي في الاختبارات (بدل خط الاختبار المربّع)، عشان القياسات تكون مثل الجوال.
import 'dart:io';

import 'package:flutter/services.dart';

Future<void> loadAppFonts() async {
  final loader = FontLoader('IBMPlexSansArabic');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
