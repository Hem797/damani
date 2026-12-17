import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import 'store.dart';

/// قفل التطبيق بالبصمة أو بقفل الجوال.
class AppLock {
  AppLock._();
  static final _auth = LocalAuthentication();

  static Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate([String? reason]) async {
    try {
      return await _auth.authenticate(
          localizedReason: reason ?? tr('افتح ضماني', 'Unlock Damani'), persistAcrossBackgrounding: true);
    } catch (e) {
      debugPrint('AppLock failed: ${e.runtimeType}');
      return false;
    }
  }
}

/// يغطي التطبيق بشاشة قفل إذا القفل مفعل: عند التشغيل، وعند الرجوع بعد دقيقة.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  /// كم يقعد التطبيق مفتوح وهو برا الواجهة قبل ما ينقفل.
  static const grace = Duration(minutes: 1);

  /// نقفل؟ [wall] من ساعة الجوال، و[mono] من عدّاد ما يتأثر بتغيير الساعة (بس يوقف لو نام الجوال).
  /// لو أحد رجّع ساعة الجوال عشان يتخطى القفل، الثنين ما يتطابقون فنقفل.
  @visibleForTesting
  static bool shouldLock(Duration wall, Duration mono) => wall.isNegative || wall > grace || mono > grace || wall < mono - const Duration(seconds: 2);

  /// ساعة الجوال (الاختبارات تغيّرها).
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool _locked = store.biometric;
  DateTime? _hiddenAt;
  final _away = Stopwatch();
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// غطاء يطلع أول ما يطلع التطبيق من الواجهة (عشان الفواتير ما تبان في قائمة التطبيقات المفتوحة).
  bool _covered = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!store.biometric) return;
    switch (state) {
      case AppLifecycleState.inactive ||
            AppLifecycleState.hidden ||
            AppLifecycleState.paused:
        if (_asking) return; // نافذة البصمة نفسها تخلي التطبيق inactive
        if (_hiddenAt == null) {
          _hiddenAt = LockGate.clock();
          _away
            ..reset()
            ..start();
        }
        if (!_covered) setState(() => _covered = true);
      case AppLifecycleState.resumed:
        if (_asking) return;
        final lock = _hiddenAt != null && LockGate.shouldLock(LockGate.clock().difference(_hiddenAt!), _away.elapsed);
        _hiddenAt = null;
        _away.stop();
        setState(() {
          _covered = false;
          if (lock) _locked = true;
        });
        if (_locked) _unlock();
      case AppLifecycleState.detached:
        break;
    }
  }

  /// للاختبارات بس: يفتح القفل بدون بصمة.
  @visibleForTesting
  void unlockForTest() => setState(() => _locked = false);

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await AppLock.authenticate();
    _asking = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    final locked = _locked && store.biometric;
    final hidden = locked || (_covered && store.biometric);
    // الشاشات تحت القفل تبقى (عشان ما تضيع حالتها) لكن مخفية تمامًا: لا لمس ولا لوحة مفاتيح
    // ولا قارئ شاشة (TalkBack / VoiceOver) — قبل كان يقدر يقرأ الفواتير ويضغط الأزرار من تحت القفل.
    return Stack(children: [
      ExcludeSemantics(
        excluding: hidden,
        child: ExcludeFocus(
          excluding: hidden,
          child: AbsorbPointer(absorbing: hidden, child: widget.child),
        ),
      ),
      if (hidden)
        Positioned.fill(
          child: BlockSemantics(
            child: StatusBar.onDark(child: Material(
              color: AppColors.surface,
              child: Container(
                decoration:
                    const BoxDecoration(gradient: AppColors.brandGradient),
                child: SafeArea(
                  child: Column(children: [
                    const Spacer(),
                    const ShieldLogo(size: 84, white: true),
                    const SizedBox(height: 16),
                    Text(tr('ضماني مقفل', 'Damani is locked'),
                        style: AppText.h1.copyWith(color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(tr('استخدم البصمة أو قفل جوالك للدخول', 'Use your fingerprint, face or phone passcode to get in'),
                        style: AppText.body.copyWith(
                            color: Colors.white.withValues(alpha: 0.85))),
                    const Spacer(),
                    if (locked)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _unlock,
                            child: SizedBox(
                              height: 54,
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.fingerprint_rounded,
                                        color: AppColors.primary700),
                                    const SizedBox(width: 8),
                                    Text(tr('فتح التطبيق', 'Unlock'),
                                        style: AppText.button.copyWith(
                                            color: AppColors.primary700)),
                                  ]),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          )),
        ),
    ]);
  }
}
