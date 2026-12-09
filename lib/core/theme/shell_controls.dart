import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The slightly domed shoulder and short lower bevel follow a shell scute.
class ScuteBorder extends OutlinedBorder {
  const ScuteBorder({super.side});

  @override
  ScuteBorder copyWith({BorderSide? side}) =>
      ScuteBorder(side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => ScuteBorder(side: side.scale(t));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final x = math.min(rect.width * .22, rect.height * .32);
    final y = rect.height * .23;
    final l = rect.left, r = rect.right, t = rect.top, b = rect.bottom;
    return Path()
      ..moveTo(l + x, t)
      ..lineTo(r - x, t)
      ..quadraticBezierTo(r - x * .76, t, r - x * .6, t + y * .21)
      ..lineTo(r - 2, t + y)
      ..quadraticBezierTo(r, t + y + 2, r, t + y + 5)
      ..lineTo(r, b - y)
      ..lineTo(r - x * .64, b - 2)
      ..quadraticBezierTo(r - x * .8, b, r - x, b)
      ..lineTo(l + x, b)
      ..quadraticBezierTo(l + x * .8, b, l + x * .64, b - 2)
      ..lineTo(l, b - y)
      ..lineTo(l, t + y + 5)
      ..quadraticBezierTo(l, t + y + 2, l + 2, t + y)
      ..lineTo(l + x * .6, t + y * .21)
      ..quadraticBezierTo(l + x * .76, t, l + x, t)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect.deflate(side.width));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.solid) {
      canvas.drawPath(
        getOuterPath(rect.deflate(side.width / 2)),
        side.toPaint(),
      );
    }
  }
}

class ShellControls {
  const ShellControls(this.colors);
  final ColorScheme colors;

  ButtonStyle get primary => _style(accent: true);

  ButtonStyle get secondary => _style(accent: false).copyWith(
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? colors.surfaceContainerLow
          : colors.secondaryContainer,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? colors.onSurface.withValues(alpha: .38)
          : colors.onSecondaryContainer,
    ),
  );

  ButtonStyle get tool => secondary.copyWith(
    iconSize: const WidgetStatePropertyAll(20),
    minimumSize: const WidgetStatePropertyAll(Size.square(38)),
    padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
    tapTargetSize: MaterialTapTargetSize.padded,
  );

  ButtonStyle _style({required bool accent}) => ButtonStyle(
    shape: const WidgetStatePropertyAll(ScuteBorder()),
    minimumSize: const WidgetStatePropertyAll(Size(48, 46)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    ),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(
        fontFamily: 'Roboto',
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: .35,
      ),
    ),
    elevation: const WidgetStatePropertyAll(0),
    splashFactory: NoSplash.splashFactory,
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? colors.primary
            : accent
            ? colors.primary.withValues(alpha: .55)
            : colors.outlineVariant,
        width: states.contains(WidgetState.focused) ? 2 : 1,
      ),
    ),
    backgroundBuilder: (context, states, child) {
      final pressed = states.contains(WidgetState.pressed);
      final active =
          states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused);
      return AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 100),
        transform: Matrix4.translationValues(0, pressed ? 1.5 : 0, 0),
        child: CustomPaint(
          painter: _CarvedFace(
            ink: accent ? colors.onPrimary : colors.onSecondaryContainer,
            accent: accent,
            pressed: pressed,
            active: active,
            disabled: states.contains(WidgetState.disabled),
          ),
          child: child,
        ),
      );
    },
  );
}

class _CarvedFace extends CustomPainter {
  const _CarvedFace({
    required this.ink,
    required this.accent,
    required this.pressed,
    required this.active,
    required this.disabled,
  });
  final Color ink;
  final bool accent, pressed, active, disabled;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (size.shortestSide < 12) return;
    final outline = const ScuteBorder().getOuterPath(rect);
    canvas.save();
    canvas.clipPath(outline);
    final wash = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(
          alpha: disabled
              ? .02
              : active
              ? .22
              : .12,
        ),
        Colors.transparent,
        Colors.black.withValues(alpha: pressed ? .16 : .08),
      ],
    );
    canvas.drawRect(rect, Paint()..shader = wash.createShader(rect));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .85
      ..color = ink.withValues(
        alpha: disabled
            ? .08
            : active
            ? .52
            : .29,
      );
    final rim = rect.deflate(accent ? 3.5 : 2.5);
    canvas.drawPath(const ScuteBorder().getOuterPath(rim), pen);
    if (accent && size.width >= 180) {
      // Separate enamel insert at each shoulder, with three engraved plates.
      for (final right in [false, true]) {
        canvas.save();
        if (right) {
          canvas.translate(size.width, 0);
          canvas.scale(-1, 1);
        }
        final h = size.height;
        final panel = Path()
          ..moveTo(0, 0)
          ..lineTo(21, 0)
          ..lineTo(34, h * .34)
          ..lineTo(29, h * .7)
          ..lineTo(15, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(
          panel,
          Paint()..color = ink.withValues(alpha: disabled ? .025 : .08),
        );
        canvas.drawPath(panel, pen);
        canvas.drawPath(
          Path()
            ..moveTo(0, h * .36)
            ..lineTo(16, h * .45)
            ..lineTo(34, h * .34)
            ..moveTo(16, h * .45)
            ..lineTo(13, h * .7)
            ..lineTo(0, h * .84)
            ..moveTo(13, h * .7)
            ..lineTo(29, h * .7),
          pen,
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CarvedFace old) =>
      ink != old.ink ||
      accent != old.accent ||
      pressed != old.pressed ||
      active != old.active ||
      disabled != old.disabled;
}

class ShellChoice extends StatelessWidget {
  const ShellChoice({
    super.key,
    required this.selected,
    required this.label,
    required this.onPressed,
    this.icon,
  });
  final bool selected;
  final Widget label;
  final Widget? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: FilledButton(
      onPressed: onPressed,
      style:
          (selected
                  ? ShellControls(Theme.of(context).colorScheme).primary
                  : ShellControls(Theme.of(context).colorScheme).secondary)
              .copyWith(
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                ),
                minimumSize: const WidgetStatePropertyAll(Size(44, 38)),
              ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            IconTheme.merge(data: const IconThemeData(size: 16), child: icon!),
            const SizedBox(width: 6),
          ],
          Flexible(child: label),
        ],
      ),
    ),
  );
}

class ShellSelector<T> extends StatelessWidget {
  const ShellSelector({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
  });
  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 5,
    runSpacing: 4,
    children: [
      for (final segment in segments)
        ShellChoice(
          selected: selected.contains(segment.value),
          label: segment.label ?? const SizedBox.shrink(),
          icon: segment.icon,
          onPressed: onSelectionChanged == null || !segment.enabled
              ? null
              : () => onSelectionChanged!({segment.value}),
        ),
    ],
  );
}

class ShellAddButton extends StatelessWidget {
  const ShellAddButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    this.label,
  });
  final VoidCallback onPressed;
  final String tooltip;
  final Widget? label;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(58, 54),
        padding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.add, size: 24),
          if (label != null) ...[const SizedBox(width: 8), label!],
        ],
      ),
    ),
  );
}
