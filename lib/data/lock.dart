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

  static Future<bool> authenticate([String reason = 'افتح ضماني']) async {
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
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
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool _locked = store.biometric;
  DateTime? _hiddenAt;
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _hiddenAt = DateTime.now();
    if (state == AppLifecycleState.resumed && store.biometric && _hiddenAt != null && !_asking) {
      final away = DateTime.now().difference(_hiddenAt!);
      _hiddenAt = null;
      if (away > const Duration(minutes: 1)) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await AppLock.authenticate();
    _asking = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (_locked && store.biometric)
          Positioned.fill(
            child: Material(
              color: AppColors.surface,
              child: Container(
                decoration: const BoxDecoration(gradient: AppColors.brandGradient),
                child: SafeArea(
                  child: Column(children: [
                    const Spacer(),
                    const ShieldLogo(size: 84, white: true),
                    const SizedBox(height: 16),
                    Text('ضماني مقفل', style: AppText.h1.copyWith(color: Colors.white)),
                    const SizedBox(height: 6),
                    Text('استخدم البصمة أو قفل جوالك للدخول', style: AppText.body.copyWith(color: Colors.white.withValues(alpha: 0.85))),
                    const Spacer(),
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
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(Icons.fingerprint_rounded, color: AppColors.primary700),
                              const SizedBox(width: 8),
                              Text('فتح التطبيق', style: AppText.button.copyWith(color: AppColors.primary700)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]);
}
