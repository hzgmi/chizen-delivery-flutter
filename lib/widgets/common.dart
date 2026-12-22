import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/format.dart';

const TextStyle chzInputStyle = TextStyle(
  fontFamily: 'Tajawal',
  fontSize: 13.5,
  fontWeight: FontWeight.w600,
  color: Colors.white,
  height: 1.4,
);

const TextStyle chzFieldLabel = TextStyle(
  fontFamily: 'Tajawal',
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: ChzColors.violet,
);

// ───────────────────────── text logo ─────────────────────────

class ChzGradientText extends StatelessWidget {
  const ChzGradientText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => ChzColors.brandGradient.createShader(bounds),
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        style: style.copyWith(
          color: Colors.white,
          fontFamily: 'Tajawal',
        ),
      ),
    );
  }
}

// ───────────────────────── containers ─────────────────────────

class ChzCard extends StatelessWidget {
  const ChzCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.gradient = ChzColors.darkGradient,
    this.borderColor = ChzColors.border,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Gradient gradient;
  final Color borderColor;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [ChzColors.purple, ChzColors.pink],
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class InlineError extends StatelessWidget {
  const InlineError({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x26EF4444),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x66EF4444)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.error_outline_rounded,
                color: ChzColors.redLight, size: 17),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFCA5A5),
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── buttons ─────────────────────────

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.gradient = ChzColors.brandGradient,
    this.busy = false,
    this.expand = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.radius = 12,
    this.fontSize = 13,
    this.elevated = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Gradient gradient;
  final bool busy;
  final bool expand;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double fontSize;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        else if (icon != null)
          Icon(icon, size: 17, color: Colors.white),
        if (busy || icon != null) const SizedBox(width: 6),
        Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.3,
          ),
        ),
      ],
    );
    final box = DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: elevated && enabled
            ? [
                BoxShadow(
                  color: ChzColors.purple.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: Padding(
            padding: padding,
            child: Center(
              widthFactor: expand ? null : 1,
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: row,
              ),
            ),
          ),
        ),
      ),
    );
    final content = Opacity(opacity: enabled || busy ? 1 : 0.55, child: box);
    if (expand) {
      return SizedBox(width: double.infinity, child: content);
    }
    return content;
  }
}

class ChzIconButton extends StatelessWidget {
  const ChzIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.color = ChzColors.violet,
    this.background = const Color(0x269B4DFF),
    this.borderColor = ChzColors.border,
    this.size = 36,
    this.iconSize = 17,
    this.radius = 10,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final Color background;
  final Color borderColor;
  final double size;
  final double iconSize;
  final double radius;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: onTap == null ? color.withValues(alpha: 0.4) : color),
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}

// ───────────────────────── badges & states ─────────────────────────

class ToneBadge extends StatelessWidget {
  const ToneBadge({super.key, required this.label, this.tone = 'violet', this.fontSize = 10.5});

  final String label;
  final String tone;
  final double fontSize;

  static Color bgFor(String tone) {
    switch (tone) {
      case 'green':
        return const Color(0x3322C55E);
      case 'red':
        return const Color(0x33EF4444);
      case 'blue':
        return const Color(0x333B82F6);
      case 'amber':
        return const Color(0x33F59E0B);
      case 'teal':
      case 'pink':
        return const Color(0x3306B6D4);
      case 'gray':
        return const Color(0x3394A3B8);
      default:
        return const Color(0x33A855F7);
    }
  }

  static Color fgFor(String tone) {
    switch (tone) {
      case 'green':
        return ChzColors.greenLight;
      case 'red':
        return ChzColors.redLight;
      case 'blue':
        return ChzColors.blueLight;
      case 'amber':
        return ChzColors.amberLight;
      case 'teal':
      case 'pink':
        return ChzColors.tealLight;
      case 'gray':
        return const Color(0xFFCBD5E1);
      default:
        return ChzColors.violetSoft;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bgFor(tone),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Tajawal',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: fgFor(tone),
          height: 1.3,
        ),
      ),
    );
  }
}

class ChipPill extends StatelessWidget {
  const ChipPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: active ? ChzColors.brandGradient : null,
          color: active ? null : const Color(0x149B4DFF),
          borderRadius: radius,
          border: Border.all(
            color: active ? Colors.transparent : ChzColors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : ChzColors.violet,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.padding});

  final String icon;
  final String text;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(vertical: 46, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(icon, style: const TextStyle(fontSize: 46)),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.trend,
    required this.accent,
    required this.accent2,
    this.valueColor,
  });

  final String icon;
  final String value;
  final String label;
  final String trend;
  final Color accent;
  final Color accent2;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: ChzColors.darkGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ChzColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 3,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [accent, accent2]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(icon, style: const TextStyle(fontSize: 26, height: 1.1)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      color: valueColor ?? Colors.white,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violet,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  trend,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.greenLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 165,
    this.spacing = 12,
    this.runSpacing = 12,
    this.maxColumns = 4,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final double runSpacing;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : minItemWidth;
        final raw = ((width + spacing) / (minItemWidth + spacing)).floor();
        var cols = raw < 1 ? 1 : raw;
        if (cols > maxColumns) cols = maxColumns;
        if (cols > children.length && children.isNotEmpty) cols = children.length;
        final itemWidth = (width - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth < 40 ? width : itemWidth, child: child),
          ],
        );
      },
    );
  }
}

// ───────────────────────── images ─────────────────────────

class ChzImage extends StatelessWidget {
  const ChzImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 10,
    this.fallback,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final Widget? fallback;

  Widget _fallbackBox() {
    final box = Container(
      width: width,
      height: height,
      constraints: (width == null || height == null)
          ? const BoxConstraints(minWidth: 44, minHeight: 44)
          : null,
      color: const Color(0x33231A44),
      alignment: Alignment.center,
      child: fallback ??
          Icon(
            Icons.image_outlined,
            color: ChzColors.violet.withValues(alpha: 0.5),
            size: 22,
          ),
    );
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: box);
  }

  @override
  Widget build(BuildContext context) {
    final u = url.trim();
    if (u.isEmpty) return _fallbackBox();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        u,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _fallbackBox(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: width,
            height: height,
            constraints: (width == null || height == null)
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            color: const Color(0x33231A44),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: ChzColors.violet),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── inputs ─────────────────────────

InputDecoration chzInput({
  String? hint,
  String? label,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    hintText: hint,
    labelText: label,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
  );
}

// ───────────────────────── feedback & dialogs ─────────────────────────

void showChzSnack(BuildContext context, String message, {bool error = false, Duration? duration}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  showChzMessengerSnack(messenger, message, error: error, duration: duration);
}

void showChzMessengerSnack(
  ScaffoldMessengerState messenger,
  String message, {
  bool error = false,
  Duration? duration,
}) {
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(14),
      duration: duration ?? const Duration(seconds: 3),
      content: Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          message,
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: Colors.white,
            height: 1.4,
          ),
        ),
      ),
    ),
  );
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'تأكيد',
  String cancelLabel = 'إلغاء',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          decoration: BoxDecoration(
            gradient: ChzColors.darkGradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ChzColors.border),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 13,
                  height: 1.7,
                  color: ChzColors.violetSoft,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(
                      cancelLabel,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: ChzColors.violet,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GradientButton(
                    label: confirmLabel,
                    gradient: danger ? ChzColors.redGradient : ChzColors.brandGradient,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return result == true;
}

Future<T?> showChzDialog<T>(
  BuildContext context, {
  required String title,
  required Widget child,
  double maxWidth = 580,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.74),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          decoration: BoxDecoration(
            gradient: ChzColors.cardGradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ChzColors.border),
          ),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChzIconButton(
                    icon: Icons.close_rounded,
                    size: 32,
                    iconSize: 16,
                    tooltip: 'إغلاق',
                    onTap: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showReceiptViewer(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.94),
    builder: (ctx) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(ctx).pop(),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: ChzImage(
                    url: url,
                    fit: BoxFit.contain,
                    radius: 10,
                    fallback: const Icon(Icons.broken_image_outlined,
                        color: ChzColors.violet, size: 56),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 26,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'اضغط في أي مكان للإغلاق · قرّب بإصبعين للتكبير',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ───────────────────────── full-screen states ─────────────────────────

class ChzLogo extends StatelessWidget {
  const ChzLogo({super.key, this.size = 44, this.radius = 12, this.withShadow = false});

  final double size;
  final double radius;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: withShadow
            ? [
                BoxShadow(
                  color: ChzColors.purple.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            decoration: const BoxDecoration(gradient: ChzColors.brandGradient),
            alignment: Alignment.center,
            child: Icon(Icons.storefront_rounded,
                color: Colors.white, size: size * 0.55),
          ),
        ),
      ),
    );
  }
}

class BootScreen extends StatelessWidget {
  const BootScreen({super.key, this.message = 'جاري تحميل لوحة التحكم...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ChzLogo(size: 74, radius: 20, withShadow: true),
              const SizedBox(height: 16),
              ChzGradientText(
                'CHIZEN',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 22),
              const SizedBox(
                width: 30,
                height: 30,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: ChzColors.violet,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.violet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MessageScreen extends StatelessWidget {
  const MessageScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: ChzColors.darkGradient,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ChzColors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(icon, style: const TextStyle(fontSize: 54)),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 13,
                          color: ChzColors.violetSoft,
                          height: 1.7,
                        ),
                      ),
                      if (actionLabel != null && onAction != null) ...[
                        const SizedBox(height: 20),
                        GradientButton(
                          label: actionLabel!,
                          expand: true,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          fontSize: 14,
                          onPressed: onAction,
                        ),
                      ],
                      if (secondaryLabel != null && onSecondary != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: onSecondary,
                          child: Text(
                            secondaryLabel!,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: ChzColors.violet,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// رقم مختصر لمجرد الاستخدام السريع في العناوين.
String shortNumber(num? n) => formatInt(n);
