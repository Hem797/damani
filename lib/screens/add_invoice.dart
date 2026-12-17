import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/device.dart';
import '../data/premium.dart';
import '../data/store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

enum AddMethod { qr, photo, upload, manual, email }

/// يبدأ إضافة فاتورة بالطريقة المختارة.
Future<void> startAdd(BuildContext context, AddMethod m) async {
  final nav = Navigator.of(context);
  switch (m) {
    case AddMethod.qr:
      nav.pushNamed(Routes.scan);
    case AddMethod.manual:
      nav.pushNamed(Routes.invoiceForm);
    case AddMethod.email:
      nav.pushNamed(Routes.emailImport);
    case AddMethod.photo:
    case AddMethod.upload:
      final path = await Device.pickImage(m == AddMethod.photo ? ImageSource.camera : ImageSource.gallery);
      if (path == null) return;
      nav.pushNamed(Routes.invoiceForm, arguments: InvoiceDraft(image: path, date: DateTime.now()));
  }
}

Future<void> showAddInvoiceSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C081815),
      builder: (ctx) {
        Widget opt(AddMethod m, IconData icon, String title, String sub, {String? badge, bool primary = false}) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: primary ? AppColors.primary50 : AppColors.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: primary ? AppColors.primary200 : AppColors.border)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    startAdd(context, m);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: primary ? AppColors.primaryFill : AppColors.bg, borderRadius: BorderRadius.circular(15)),
                        child: Icon(icon, size: 26, color: primary ? Colors.white : AppColors.primary600),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text(title, style: AppText.title),
                            if (badge != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(color: AppColors.gold500, borderRadius: BorderRadius.circular(10)),
                                child: Text(badge, style: AppText.label.copyWith(fontSize: 10, fontWeight: FontWeight.w700, color: const Color(0xFF3B2A06))),
                              ),
                            ],
                          ]),
                          Text(sub, style: AppText.caption),
                        ]),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                    ]),
                  ),
                ),
              ),
            );

        return Container(
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(28)), boxShadow: AppShadows.sheet),
          padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.paddingOf(ctx).bottom),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('إضافة فاتورة جديدة', 'Add a new invoice'), style: AppText.h2),
                  Text(tr('اختر الطريقة المناسبة لك', 'Choose how you’d like to add it'), style: AppText.caption),
                ]),
              ),
              CircleIconButton(Icons.close_rounded, label: tr('إغلاق', 'Close'), size: 44, iconSize: 20, bg: AppColors.bg, bordered: false, onTap: () => Navigator.of(ctx).pop()),
            ]),
            const SizedBox(height: 14),
            opt(AddMethod.qr, Icons.qr_code_scanner_rounded, tr('مسح رمز QR', 'Scan QR code'), tr('تعبئة تلقائية لبيانات الفاتورة الضريبية', 'Fills in your tax invoice details automatically'), badge: tr('الأسرع', 'Fastest'), primary: true),
            opt(AddMethod.photo, Icons.photo_camera_outlined, tr('تصوير الفاتورة', 'Take a photo'), tr('نحفظ نسخة واضحة مع بيانات الفاتورة', 'Keeps a clear copy with the invoice details')),
            opt(AddMethod.upload, Icons.upload_file_outlined, tr('رفع صورة الفاتورة', 'Upload an image'), tr('من المعرض أو لقطة شاشة لفاتورة إلكترونية', 'From your photos, or a screenshot of an e-invoice')),
            opt(AddMethod.manual, Icons.edit_note_rounded, tr('إدخال يدوي', 'Enter manually'), tr('أدخل البيانات بنفسك خلال دقيقة', 'Type in the details in about a minute')),
            if (Premium.canUse(Feature.emailImport)) opt(AddMethod.email, Icons.mark_email_read_outlined, tr('من الإيميل', 'From email'), tr('فواتير نون وأمازون وجرير وإكسترا', 'noon, Amazon, Jarir and eXtra invoices')),
          ])),
        );
      },
    );
