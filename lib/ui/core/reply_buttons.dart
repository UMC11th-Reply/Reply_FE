import 'package:flutter/material.dart';

import 'reply_icon.dart';
import 'reply_tokens.dart';

enum ReplyPillType { light, dark, gray }

enum _ButtonKind { primary, destructive, purple, text, simple, pill, link }

WidgetStateProperty<Color> _colors(
  Color normal,
  Color pressed,
  Color disabled,
) => WidgetStateProperty.resolveWith((states) {
  if (states.contains(WidgetState.disabled)) return disabled;
  return states.contains(WidgetState.pressed) ? pressed : normal;
});

/// onPressed가 null이면 비활성화한다. 너비는 부모 제약을 따른다.
class ReplyButton extends StatelessWidget {
  const ReplyButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.showArrow = false,
    bool destructive = false,
  }) : _kind = destructive ? _ButtonKind.destructive : _ButtonKind.primary,
       type = null,
       disabledLabelColor = null;
  const ReplyButton.purple({
    super.key,
    required this.label,
    required this.onPressed,
  }) : _kind = _ButtonKind.purple,
       showArrow = false,
       type = null,
       disabledLabelColor = null;
  const ReplyButton.text({
    super.key,
    required this.label,
    required this.onPressed,
  }) : _kind = _ButtonKind.text,
       showArrow = false,
       type = null,
       disabledLabelColor = null;
  const ReplyButton.simple({
    super.key,
    required this.label,
    required this.onPressed,
  }) : _kind = _ButtonKind.simple,
       showArrow = false,
       type = null,
       disabledLabelColor = null;
  const ReplyButton.pill({
    super.key,
    required this.label,
    required this.onPressed,
    ReplyPillType this.type = ReplyPillType.light,
    this.disabledLabelColor,
    this.showArrow = false,
  }) : _kind = _ButtonKind.pill;
  const ReplyButton.link({
    super.key,
    required this.label,
    required this.onPressed,
  }) : _kind = _ButtonKind.link,
       showArrow = true,
       type = null,
       disabledLabelColor = null;

  final _ButtonKind _kind;
  final String label;
  final VoidCallback? onPressed;
  final bool showArrow;
  final ReplyPillType? type;
  final Color? disabledLabelColor;

  WidgetStateProperty<Color> get _background => switch (_kind) {
    _ButtonKind.primary => _colors(
      ReplyColors.black,
      ReplyColors.gray800,
      ReplyColors.gray100,
    ),
    _ButtonKind.destructive => _colors(
      ReplyColors.error,
      ReplyColors.error,
      ReplyColors.gray100,
    ),
    _ButtonKind.purple => _colors(
      ReplyColors.main500,
      ReplyColors.main700,
      ReplyColors.gray200,
    ),
    _ButtonKind.pill => switch (type!) {
      ReplyPillType.light => _colors(
        ReplyColors.white,
        ReplyColors.gray100,
        ReplyColors.gray100,
      ),
      ReplyPillType.dark => _colors(
        ReplyColors.black,
        ReplyColors.gray800,
        ReplyColors.gray100,
      ),
      ReplyPillType.gray => _colors(
        ReplyColors.gray100,
        ReplyColors.gray200,
        ReplyColors.gray100,
      ),
    },
    _ => const WidgetStatePropertyAll(Colors.transparent),
  };

  WidgetStateProperty<Color> get _foreground => switch (_kind) {
    _ButtonKind.text || _ButtonKind.link => _colors(
      ReplyColors.gray600,
      ReplyColors.gray900,
      ReplyColors.gray200,
    ),
    _ButtonKind.simple => const WidgetStatePropertyAll(ReplyColors.gray600),
    _ButtonKind.pill when type != ReplyPillType.dark => _colors(
      ReplyColors.black,
      ReplyColors.black,
      disabledLabelColor ?? ReplyColors.gray400,
    ),
    _ => _colors(ReplyColors.white, ReplyColors.white, ReplyColors.gray400),
  };

  @override
  Widget build(BuildContext context) {
    final (height, radius, style) = switch (_kind) {
      _ButtonKind.primary || _ButtonKind.destructive => (
        52.0,
        ReplyRadius.r14,
        ReplyTextStyles.bodyMBold,
      ),
      _ButtonKind.purple => (56.0, ReplyRadius.r16, ReplyTextStyles.bodyMLBold),
      _ButtonKind.text => (40.0, ReplyRadius.r14, ReplyTextStyles.bodySMedium),
      _ButtonKind.simple => (39.0, BorderRadius.zero, ReplyTextStyles.bodyMS),
      _ButtonKind.pill => (37.0, ReplyRadius.r18, ReplyTextStyles.bodySBold),
      _ButtonKind.link => (
        21.0,
        BorderRadius.zero,
        ReplyTextStyles.bodySMedium,
      ),
    };
    final padding = switch (_kind) {
      _ButtonKind.pill => const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s14,
        vertical: ReplySpacing.s8,
      ),
      _ButtonKind.simple => const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s12,
        vertical: ReplySpacing.s8,
      ),
      _ => EdgeInsets.zero,
    };
    final link = _kind == _ButtonKind.link;
    final smallArrow = link || _kind == _ButtonKind.pill;
    final text = Text(label, textAlign: TextAlign.center);
    return TextButton(
      onPressed: onPressed,
      clipBehavior: Clip.none,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        padding: WidgetStatePropertyAll(padding),
        tapTargetSize: link
            ? MaterialTapTargetSize.padded
            : MaterialTapTargetSize.shrinkWrap,
        visualDensity: link
            ? VisualDensity.comfortable
            : VisualDensity.standard,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: radius),
        ),
        textStyle: WidgetStatePropertyAll(style),
        foregroundColor: _foreground,
        backgroundColor: _background,
        animationDuration: Duration.zero,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
        backgroundBuilder: _kind != _ButtonKind.purple
            ? null
            : (context, states, child) {
                if (states.contains(WidgetState.pressed) ||
                    states.contains(WidgetState.disabled)) {
                  return child!;
                }
                return DecoratedBox(
                  decoration: const BoxDecoration(
                    color: ReplyColors.main500,
                    borderRadius: ReplyRadius.r16,
                    boxShadow: ReplyShadows.primaryButton,
                  ),
                  child: child,
                );
              },
      ),
      child: !showArrow
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: smallArrow ? ReplySpacing.s2 : ReplySpacing.s4,
              children: [
                Flexible(child: text),
                Builder(
                  builder: (context) => ReplyIcon(
                    ReplyGlyph.chevron,
                    size: smallArrow ? 16 : 20,
                    color: DefaultTextStyle.of(context).style.color,
                  ),
                ),
              ],
            ),
    );
  }
}

class ReplySelectChip extends StatelessWidget {
  const ReplySelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final active = selected && onSelected != null;
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: onSelected == null ? null : () => onSelected!(!selected),
        style: TextButton.styleFrom(
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(
            horizontal: ReplySpacing.s16,
            vertical: ReplySpacing.s10,
          ),
          backgroundColor: active ? ReplyColors.main500 : ReplyColors.gray100,
          disabledBackgroundColor: ReplyColors.gray100,
          foregroundColor: active ? ReplyColors.white : ReplyColors.gray800,
          disabledForegroundColor: ReplyColors.gray200,
          textStyle: active
              ? ReplyTextStyles.bodySBold
              : ReplyTextStyles.bodySMedium,
          shape: const RoundedRectangleBorder(borderRadius: ReplyRadius.r20),
        ),
        child: Text(label),
      ),
    );
  }
}
