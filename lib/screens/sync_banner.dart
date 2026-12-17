import 'dart:async';

import 'package:flutter/material.dart';

import '../data/cloud.dart';
import '../data/device.dart';
import '../data/rate_limit.dart';
import '../data/store.dart';
import '../theme/app_theme.dart';

/// مزامنة يدوية بحد (القاعدة 15): ما يقدر يضغطها كثير ورا بعض.
Future<void> syncNow(BuildContext context) async {
  try {
    Limits.manualSync.hit();
  } on RateLimited catch (e) {
    Device.toast(context, e.message, icon: Icons.hourglass_bottom_rounded);
    return;
  }
  final cloud = Cloud.instance;
  await cloud.pull();
  if (!context.mounted) return;
  final ok = cloud.lastError == null && !cloud.pending;
  Device.toast(context, ok ? tr('كل فواتيرك محفوظة في حسابك', 'All your invoices are saved to your account') : tr('النت ضعيف — بنكمل المحاولة لحالنا', 'Weak connection — we’ll keep trying'), icon: ok ? Icons.cloud_done_rounded : Icons.cloud_off_outlined);
}

/// شريط يطلع بس لما فيه تعديلات ما وصلت للسيرفر (النت انقطع)، ويقول للمستخدم إنها محفوظة على جواله وبترتفع لحالها.
class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Cloud.instance,
        builder: (context, _) {
          final cloud = Cloud.instance;
          if (!cloud.signedIn || cloud.lastError == null || !cloud.pending) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
                decoration: BoxDecoration(color: AppColors.gold500.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.cloud_off_outlined, size: 20, color: AppColors.gold500),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr('النت مقطوع أو ضعيف: تعديلاتك محفوظة على جوالك، وبترتفع لحسابك لحالها', 'You’re offline or the connection is weak. Your changes are saved on this phone and will sync automatically.'), style: AppText.caption.copyWith(color: AppColors.textPrimary))),
                  TextButton(
                    onPressed: cloud.syncing ? null : () => syncNow(context),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                    child: Text(cloud.syncing ? '...' : tr('حاول الحين', 'Try now')),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}
