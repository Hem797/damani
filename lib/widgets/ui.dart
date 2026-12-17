import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────── Logo ───────────────────────────────

/// شعار ضماني: درع بحافة فاتورة مسننة وعلامة صح.
class ShieldLogo extends StatelessWidget {
  const ShieldLogo({super.key, this.size = 48, this.white = false});
  final double size;
  final bool white;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _ShieldPainter(white));
}

class _ShieldPainter extends CustomPainter {
  _ShieldPainter(this.white);
  final bool white;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    canvas.scale(s);
    final p = Path()..moveTo(22, 26);
    const teeth = [29.6, 37.2, 44.8, 52.4, 60.0, 67.6, 75.2, 82.8, 90.4, 98.0];
    for (var i = 0; i < teeth.length; i++) {
      p.lineTo(teeth[i], i.isEven ? 17 : 26);
    }
    p
      ..lineTo(98, 60)
      ..cubicTo(98, 84, 80, 98, 60, 106)
      ..cubicTo(40, 98, 22, 84, 22, 60)
      ..close();
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round;
    if (white) {
      fill.color = Colors.white;
      stroke.color = Colors.white;
    } else {
      final shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF14A88F), Color(0xFF0A5C50)])
          .createShader(const Rect.fromLTWH(0, 0, 120, 120));
      fill.shader = shader;
      stroke.shader = shader;
    }
    canvas
      ..drawPath(p, fill)
      ..drawPath(p, stroke);
    final check = Path()
      ..moveTo(41, 63)
      ..lineTo(54, 76)
      ..lineTo(80, 48);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = white ? AppColors.primary600 : Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _ShieldPainter old) => old.white != white;
}

// ─────────────────────────────── Basics ───────────────────────────────

class AppCard extends StatelessWidget {
  AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 20, this.onTap, Color? color}) : color = color ?? AppColors.surface;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: r, boxShadow: AppShadows.card),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// بطاقة تقترح خطوة على المستخدم: عنوان وسطر شرح وزر، ومعها «لا» اختياري.
class CalloutCard extends StatelessWidget {
  const CalloutCard({super.key, required this.icon, required this.title, required this.sub, required this.action, required this.onAction, this.dismiss, this.onDismiss, this.tone = Tone.gold});
  final IconData icon;
  final Tone tone;
  final String title, sub, action;
  final VoidCallback onAction;
  final String? dismiss;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ProductTile(icon: icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.title),
                  Text(sub, style: AppText.caption),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: AppButton(action, kind: ButtonKind.secondary, height: 46, onPressed: onAction)),
              if (dismiss != null) ...[
                const SizedBox(width: 8),
                TextButton(onPressed: onDismiss, style: TextButton.styleFrom(minimumSize: const Size(48, 46)), child: Text(dismiss!)),
              ],
            ]),
          ]),
        ),
      );
}

/// يسأل قبل خطوة ما ترجع. true = وافق.
Future<bool> confirmAction(BuildContext context, String title, String body, String action, {bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(title, style: AppText.h3),
        content: Text(body, style: AppText.body),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء', 'Cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(action, style: TextStyle(color: danger ? AppColors.dangerText : AppColors.primary600, fontWeight: FontWeight.w700))),
        ],
      ),
    ) ??
    false;

/// نافذة سفلية بشكل التطبيق. [tall] للي فيها كتابة أو نص طويل: ما تنحصر بنص الشاشة.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder, {bool tall = false}) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: tall,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: builder,
    );

/// المقبض الصغير فوق النافذة السفلية.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Container(width: 40, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)));
}

/// نافذة اختيارات: مقبض وعنوان وتحته الخيارات.
class OptionsSheet extends StatelessWidget {
  const OptionsSheet({super.key, required this.title, required this.options});
  final String title;
  final List<Widget> options;
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Center(child: SheetHandle()),
            const SizedBox(height: 12),
            Text(title, style: AppText.h3),
            const SizedBox(height: 8),
            ...options,
          ]),
        ),
      );
}

/// حالة فارغة لطيفة.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.sub, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? sub, action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Column(children: [
          Container(width: 72, height: 72, decoration: BoxDecoration(color: AppColors.primary50, shape: BoxShape.circle), child: Icon(icon, size: 34, color: AppColors.primary500)),
          const SizedBox(height: 12),
          Text(title, style: AppText.title, textAlign: TextAlign.center),
          if (sub != null) Text(sub!, style: AppText.caption, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 14), AppButton(action!, expand: false, icon: Icons.add_rounded, onPressed: onAction)],
        ]),
      );
}

/// أيقونة المنتج داخل مربع ملوّن.
class ProductTile extends StatelessWidget {
  const ProductTile({super.key, required this.icon, this.tone = Tone.primary, this.size = 44, this.radius});
  final IconData icon;
  final Tone tone;
  final double size;
  final double? radius;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(radius ?? size * 0.32)),
        child: Icon(icon, size: size * 0.54, color: tone.fg),
      );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.label});
  final WarrantyStatus status;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final (text, fg, bg, icon) = switch (status) {
      WarrantyStatus.active => (tr('ساري', 'Active'), AppColors.successText, AppColors.success50, Icons.check_circle_rounded),
      WarrantyStatus.expiring => (tr('ينتهي قريبًا', 'Expiring soon'), AppColors.warningText, AppColors.warning50, Icons.schedule_rounded),
      WarrantyStatus.expired => (tr('منتهي', 'Expired'), AppColors.dangerText, AppColors.danger50, Icons.cancel_rounded),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 4),
        Text(label ?? text, style: AppText.label.copyWith(color: fg)),
      ]),
    );
  }
}

enum ButtonKind { primary, secondary, outline, ghost }

class AppButton extends StatelessWidget {
  const AppButton(this.label, {super.key, this.onPressed, this.icon, this.kind = ButtonKind.primary, this.expand = true, this.height = 52, this.loading = false});
  final String label;

  /// يشتغل الحين (يرسل للسيرفر): دائرة تحميل بدل الأيقونة، والزر ما ينضغط.
  final bool loading;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ButtonKind kind;
  final bool expand;
  final double height;
  @override
  Widget build(BuildContext context) {
    final fg = kind == ButtonKind.primary ? Colors.white : AppColors.primary700;
    final decoration = switch (kind) {
      ButtonKind.primary => BoxDecoration(gradient: AppColors.buttonGradient, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.float),
      ButtonKind.secondary => BoxDecoration(color: AppColors.primary50, borderRadius: BorderRadius.circular(16)),
      ButtonKind.outline => BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.primary200, width: 1.5)),
      ButtonKind.ghost => BoxDecoration(borderRadius: BorderRadius.circular(16)),
    };
    final enabled = onPressed != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      // الزر المعطّل باهت عشان يبان إنه ما ينضغط (إلا وقت التحميل: يبقى واضح ومعه دائرة)
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled || loading ? 1 : 0.5,
        child: SizedBox(
          width: expand ? double.infinity : null,
          height: height,
          child: DecoratedBox(
            decoration: decoration,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? onPressed : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (loading) ...[SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg)), const SizedBox(width: 10)]
                    else if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
                    Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.button.copyWith(color: fg))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CircleIconButton extends StatelessWidget {
  /// [label]: وش يسوي الزر، لقارئ الشاشة وللضغطة الطويلة. null بس لو اللي فوقه مسمّيه (قائمة منسدلة مثلًا).
  CircleIconButton(this.icon, {super.key, required this.label, this.onTap, this.size = 44, this.iconSize = 22, Color? bg, Color? color, this.bordered = true, this.badge}) : bg = bg ?? AppColors.surface, color = color ?? AppColors.textPrimary;
  final IconData icon;
  final String? label;
  final VoidCallback? onTap;
  final double size, iconSize;
  final Color bg, color;
  final bool bordered;
  final int? badge;
  @override
  Widget build(BuildContext context) {
    final circle = Material(
      color: bg,
      shape: CircleBorder(side: bordered ? BorderSide(color: AppColors.border) : BorderSide.none),
      child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox.square(dimension: size, child: Icon(icon, size: iconSize, color: color))),
    );
    final btn = label == null ? circle : Tooltip(message: label, child: Semantics(button: true, child: circle));
    if (badge == null) return btn;
    return Stack(clipBehavior: Clip.none, children: [
      btn,
      PositionedDirectional(
        end: 2,
        top: 2,
        child: ExcludeSemantics(child: Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.dangerFill, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
          child: Text(badge! > 9 ? '9+' : '$badge', style: AppText.label.copyWith(fontSize: 9, height: 1, color: Colors.white)),
        )),
      ),
    ]);
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: AppText.h3)),
        if (action != null)
          Semantics(
            container: true,
            button: true,
            child: InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: minTap,
              constraints: const BoxConstraints(minWidth: minTap),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                Text(action!, style: AppText.captionMedium.copyWith(color: AppColors.primary600)),
                Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary600),
              ]),
            ),
          )),
      ]);
}

/// شريط علوي بزر رجوع دائري.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.subtitle, this.actions = const [], this.showBack = true, this.onBack});
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 60,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            if (showBack) CircleIconButton(Icons.arrow_back_rounded, label: tr('رجوع', 'Back'), onTap: onBack ?? () => Navigator.of(context).maybePop()),
            if (showBack) const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (subtitle != null) Text(subtitle!, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            for (final a in actions) ...[const SizedBox(width: 8), a],
          ]),
        ),
      );
}

class ProgressLine extends StatelessWidget {
  ProgressLine({super.key, required this.value, Color? color, Color? track, this.height = 6}) : color = color ?? AppColors.primary600, track = track ?? AppColors.divider;
  final double value;
  final Color color, track;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(height: height, child: LinearProgressIndicator(value: value, color: color, backgroundColor: track)),
      );
}

/// مبلغ بالريال: الرقم + «ر.س».
class Money extends StatelessWidget {
  Money(this.amount, {super.key, this.size = 15, this.weight = FontWeight.w700, Color? color, this.decimals = 0, this.currencySize}) : color = color ?? AppColors.textPrimary;
  final double amount;
  final double size;
  final FontWeight weight;
  final Color color;
  final int decimals;
  final double? currencySize;
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: fmt(amount, decimals), style: TextStyle(fontWeight: weight)),
          TextSpan(text: tr(' ر.س', ' SAR'), style: TextStyle(fontSize: currencySize ?? size * 0.72, fontWeight: FontWeight.w500)),
        ]),
        style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: size, height: 1.45, color: color),
      );
}

/// أصغر مكان ينضغط بسهولة (إرشادات أبل 44، والشكل ممكن يكون أصغر منه).
const double minTap = 44;

class AppToggle extends StatelessWidget {
  const AppToggle({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        toggled: value,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: SizedBox(width: 50, height: minTap, child: Center(child: ToggleShape(value))),
        ),
      );
}

/// شكل الزر لحاله (لو السطر كله هو اللي ينضغط).
class ToggleShape extends StatelessWidget {
  const ToggleShape(this.value, {super.key});
  final bool value;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 46,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: value ? AppColors.primaryFill : AppColors.muted, borderRadius: BorderRadius.circular(14)),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x38000000), blurRadius: 3, offset: Offset(0, 1))]),
            ),
          ),
        );
}

class SelectChip extends StatelessWidget {
  const SelectChip(this.label, {super.key, this.selected = false, this.onTap, this.icon, this.count, this.height = 36, this.expand = false});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final int? count;
  final double height;
  final bool expand;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.textSecondary;
    // لو المكان ضيّق نصغّر الكلمة كاملة بدل ما تنقص
    Widget whole(Widget row) => expand ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: row)) : row;
    // مكان الضغط 44 حتى لو شكل الزر أصغر، فالمسافة بين السطور في Wrap تكون صفر (runSpacing: 0)
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minTap, minWidth: minTap),
          child: Center(
            widthFactor: expand ? null : 1,
            heightFactor: 1,
            child: Container(
          height: height,
          decoration: ShapeDecoration(
            color: selected ? AppColors.primaryFill : AppColors.surface,
            shape: StadiumBorder(side: selected ? BorderSide.none : BorderSide(color: AppColors.border)),
          ),
          padding: EdgeInsets.symmetric(horizontal: expand ? 8 : 12),
          child: whole(Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 17, color: selected ? Colors.white : AppColors.primary600), const SizedBox(width: 5)],
            Flexible(child: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: AppText.caption.copyWith(fontSize: 13, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: fg))),
            if (count != null) ...[
              const SizedBox(width: 5),
              Container(
                height: 18,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: selected ? Colors.black.withValues(alpha: 0.18) : AppColors.bg, borderRadius: BorderRadius.circular(9)),
                child: Text('$count', style: AppText.label.copyWith(fontSize: 10, height: 1.2, color: fg)),
              ),
            ],
          ])),
            ),
          ),
        ),
      ),
    );
  }
}

/// صف (عنوان : قيمة) مع فاصل.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, {super.key, this.value, this.valueWidget, this.last = false, this.icon});
  final String label;
  final String? value;
  final Widget? valueWidget;
  final bool last;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, size: 18, color: AppColors.textTertiary), const SizedBox(width: 10)],
            Expanded(child: Text(label, style: AppText.body.copyWith(color: AppColors.textSecondary))),
            valueWidget ?? Text(value ?? '', style: AppText.bodyMedium),
          ]),
        ),
        if (!last) Divider(height: 1, color: AppColors.divider),
      ]);
}

/// صف فاتورة في القوائم.
class InvoiceRow extends StatelessWidget {
  const InvoiceRow(this.p, {super.key, this.onTap, this.last = false, this.badge});
  final Product p;
  final VoidCallback? onTap;
  final bool last;
  final String? badge;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              ProductTile(icon: p.icon, tone: p.tone, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, style: AppText.title.copyWith(fontSize: 14, height: 1.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${p.store} · ${p.date}', style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Money(p.price, size: 14),
                const SizedBox(height: 4),
                StatusBadge(status: p.status, label: badge ?? p.badge),
              ]),
            ]),
          ),
          if (!last) Divider(height: 1, indent: 72, endIndent: 14, color: AppColors.divider),
        ]),
      );
}

// ─────────────────────────────── Charts ───────────────────────────────

/// حلقة الضمان المتبقي.
class RingPainter extends CustomPainter {
  RingPainter({required this.value, required this.color, this.track = Colors.white, this.stroke = 9});
  final double value;
  final Color color, track;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value.clamp(0.0, 0.999), false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color);
  }

  @override
  bool shouldRepaint(covariant RingPainter old) => old.value != value || old.color != color;
}

/// مخطط دائري مجوّف للفئات.
class DonutPainter extends CustomPainter {
  DonutPainter(this.parts, {this.stroke = 18, this.gap = 0.06});
  final List<(double, Color)> parts;
  final double stroke, gap;
  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(stroke / 2);
    var a = -math.pi / 2;
    for (final (f, c) in parts) {
      final sweep = f * math.pi * 2;
      canvas.drawArc(r, a + gap / 2, sweep - gap, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = c);
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant DonutPainter old) => false;
}

/// زوايا إطار المسح.
class CornersPainter extends CustomPainter {
  const CornersPainter({this.color = AppColors.gold500, this.len = 22, this.width = 4});
  final Color color;
  final double len, width;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final w = size.width, h = size.height, d = width / 2;
    final path = Path()
      ..moveTo(d, len)
      ..lineTo(d, d)
      ..lineTo(len, d)
      ..moveTo(w - len, d)
      ..lineTo(w - d, d)
      ..lineTo(w - d, len)
      ..moveTo(d, h - len)
      ..lineTo(d, h - d)
      ..lineTo(len, h - d)
      ..moveTo(w - len, h - d)
      ..lineTo(w - d, h - d)
      ..lineTo(w - d, h - len);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CornersPainter old) => false;
}

/// شريط سفلي ثابت فيه زر/أزرار.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: AppColors.surface, boxShadow: AppShadows.sheet),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
        child: child,
      );
}

/// رقم جوال يُعرض دائمًا من اليسار لليمين (+966 55 123 4821).
class PhoneText extends StatelessWidget {
  const PhoneText(this.phone, {super.key, required this.style});
  final String phone;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final parts = phone.replaceAll('\u200E', '').trim().split(' ');
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < parts.length; i++) ...[if (i > 0) SizedBox(width: (style.fontSize ?? 14) * 0.3), Text(parts[i], style: style)],
      ]),
    );
  }
}
