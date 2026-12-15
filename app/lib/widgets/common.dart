import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'app_icon.dart';

/// Coloca um espaço de [gap] entre os itens de uma linha.
List<Widget> withGap(List<Widget> children, double gap, {Axis axis = Axis.horizontal}) {
  final result = <Widget>[];
  for (var i = 0; i < children.length; i++) {
    if (i > 0) result.add(axis == Axis.horizontal ? SizedBox(width: gap) : SizedBox(height: gap));
    result.add(children[i]);
  }
  return result;
}

/// Seta para a direita (o ícone "arrow" girado 180°, classe .arrow-right).
class ArrowRight extends StatelessWidget {
  const ArrowRight({super.key, this.size = 18, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Transform.rotate(angle: math.pi, child: AppIcon('arrow', size: size, color: color));
}

/// Área tocável que encolhe um pouco ao tocar (button:active { scale(.98) }).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    this.onTap,
    this.child,
    this.builder,
    this.scale = 0.98,
    this.enabled = true,
    this.semanticsLabel,
  }) : assert(child != null || builder != null);

  final VoidCallback? onTap;
  final Widget? child;
  final Widget Function(BuildContext context, bool pressed)? builder;
  final double scale;
  final bool enabled;
  final String? semanticsLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final child = widget.builder != null ? widget.builder!(context, _pressed) : widget.child!;
    return Semantics(
      button: true,
      enabled: active,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: active ? (_) => _set(true) : null,
        onTapUp: active ? (_) => _set(false) : null,
        onTapCancel: active ? () => _set(false) : null,
        onTap: active ? widget.onTap : null,
        child: AnimatedScale(
          scale: _pressed ? widget.scale : 1,
          duration: const Duration(milliseconds: 80),
          child: child,
        ),
      ),
    );
  }
}

enum ButtonKind { primary, secondary, outline, whatsapp }

/// Botão principal (.button, .button.secondary, .button.outline, .whatsapp-button).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.children,
    this.onPressed,
    this.kind = ButtonKind.primary,
    this.minHeight = 52,
    this.fontSize = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 22),
    this.radius = 14,
    this.gap = 9,
    this.expand = false,
    this.disabledBackground,
    this.disabledForeground,
  });

  final List<Widget> children;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final double minHeight;
  final double fontSize;
  final EdgeInsets padding;
  final double radius;
  final double gap;
  final bool expand;

  /// Quando informadas, o botão desativado usa estas cores em vez de ficar transparente.
  final Color? disabledBackground;
  final Color? disabledForeground;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    Color background;
    Color foreground;
    Border? border;
    switch (kind) {
      case ButtonKind.primary:
        background = AppColors.brand;
        foreground = AppColors.white;
        break;
      case ButtonKind.secondary:
        background = AppColors.white;
        foreground = AppColors.brand;
        border = Border.all(color: AppColors.border);
        break;
      case ButtonKind.outline:
        background = AppColors.white;
        foreground = AppColors.brand;
        border = Border.all(color: AppColors.brand, width: 1.5);
        break;
      case ButtonKind.whatsapp:
        background = AppColors.whatsapp;
        foreground = AppColors.white;
        break;
    }
    final useCustomDisabled = !enabled && disabledBackground != null;
    if (useCustomDisabled) {
      background = disabledBackground!;
      foreground = disabledForeground ?? foreground;
      border = null;
    }

    Widget content = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        border: border,
      ),
      child: DefaultTextStyle(
        style: ts(fontSize, weight: FontWeight.w600, color: foreground),
        textAlign: TextAlign.center,
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: withGap(children, gap),
        ),
      ),
    );
    if (!enabled && !useCustomDisabled) content = Opacity(opacity: 0.5, child: content);
    return Pressable(onTap: onPressed, child: content);
  }
}

/// Botão de texto (.text-button).
class TextLink extends StatelessWidget {
  const TextLink({
    super.key,
    required this.children,
    this.onTap,
    this.fontSize = 12,
    this.gap = 6,
    this.minHeight = 40,
    this.minWidth = 0,
    this.color = AppColors.brand,
    this.weight = FontWeight.w600,
    this.underline = false,
  });

  final List<Widget> children;
  final VoidCallback? onTap;
  final double fontSize;
  final double gap;
  final double minHeight;
  final double minWidth;
  final Color color;
  final FontWeight weight;
  final bool underline;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight, minWidth: minWidth),
        child: DefaultTextStyle(
          style: ts(
            fontSize,
            weight: weight,
            color: color,
            decoration: underline ? TextDecoration.underline : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: withGap(children, gap),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta arredondada (.chip).
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.children,
    this.onTap,
    this.active = false,
    this.background = AppColors.white,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
    this.minHeight = 36,
    this.gap = 7,
    this.shadow = false,
  });

  final List<Widget> children;
  final VoidCallback? onTap;
  final bool active;
  final Color background;
  final double fontSize;
  final EdgeInsets padding;
  final double minHeight;
  final double gap;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      decoration: BoxDecoration(
        color: active ? AppColors.brand : background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: active ? AppColors.brand : AppColors.border),
        boxShadow: shadow ? const <BoxShadow>[BoxShadow(color: Color(0x0A0F1F2A), offset: Offset(0, 2), blurRadius: 6)] : null,
      ),
      child: DefaultTextStyle(
        style: ts(fontSize, weight: FontWeight.w500, color: active ? AppColors.white : AppColors.secondary),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: withGap(children, gap),
        ),
      ),
    );
    if (onTap == null) return chip;
    return Pressable(onTap: onTap, child: chip);
  }
}

/// Botão redondo só com ícone (.icon-button).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 44,
    this.background = AppColors.transparent,
    this.semanticsLabel,
  });

  final Widget icon;
  final VoidCallback? onTap;
  final double size;
  final Color background;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticsLabel: semanticsLabel,
      builder: (context, pressed) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pressed && background == AppColors.transparent ? AppColors.soft : background,
        ),
        alignment: Alignment.center,
        child: IconTheme.merge(
          data: const IconThemeData(color: AppColors.brand),
          child: DefaultTextStyle.merge(style: const TextStyle(color: AppColors.brand), child: icon),
        ),
      ),
    );
  }
}

/// Indicador de carregamento (.spinner): três quartos de círculo girando.
class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = 20, this.color, this.strokeWidth = 2});
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
    ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? DefaultTextStyle.of(context).style.color ?? AppColors.brand;
    return RotationTransition(
      turns: _controller,
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _ArcPainter(color: color, strokeWidth: widget.strokeWidth),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({required this.color, required this.strokeWidth});
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rect = Offset.zero & size;
    canvas.drawArc(rect.deflate(strokeWidth / 2), math.pi / 4, math.pi * 1.5, false, paint);
  }

  @override
  bool shouldRepaint(_ArcPainter oldDelegate) => oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Interruptor liga/desliga (.switch).
class ToggleSwitch extends StatelessWidget {
  const ToggleSwitch({super.key, required this.value, required this.onChanged, this.semanticsLabel});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: semanticsLabel,
      child: Pressable(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 26,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? AppColors.teal : const Color(0xFFD0DBE0),
            borderRadius: BorderRadius.circular(30),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 150),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[BoxShadow(color: Color(0x200F1F2A), offset: Offset(0, 1), blurRadius: 3)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bolinha de opção (input type="radio" com accent-color da marca).
class RadioDot extends StatelessWidget {
  const RadioDot({super.key, required this.checked, this.size = 19});
  final bool checked;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.white,
        border: Border.all(color: checked ? AppColors.brand : const Color(0xFF8A97A0), width: checked ? 2 : 1.5),
      ),
      alignment: Alignment.center,
      child: checked
          ? Container(
              width: size * 0.5,
              height: size * 0.5,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.brand),
            )
          : null,
    );
  }
}

/// Caixa de seleção (input type="checkbox" com accent-color da marca).
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.checked, this.size = 20, this.invalid = false});
  final bool checked;
  final double size;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: checked ? AppColors.brand : AppColors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: checked ? AppColors.brand : (invalid ? AppColors.error : const Color(0xFF8A97A0)),
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: checked ? AppIcon('check', size: size * 0.8, color: AppColors.white, strokeWidth: 3) : null,
    );
  }
}

/// O perfil do prestador sobe de baixo até cobrir a tela, com cantos arredondados
/// que se desfazem no fim e um fundo que escurece. Roda uma vez, ao ser criado.
class PerfilSobe extends StatefulWidget {
  const PerfilSobe({super.key, required this.child});
  final Widget child;

  @override
  State<PerfilSobe> createState() => _PerfilSobeState();
}

class _PerfilSobeState extends State<PerfilSobe> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))
    ..forward();
  late final Animation<double> _curva = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        FadeTransition(opacity: _curva, child: const ColoredBox(color: AppColors.overlay)),
        AnimatedBuilder(
          animation: _curva,
          child: widget.child,
          builder: (context, child) {
            final t = _curva.value;
            return FractionalTranslation(
              translation: Offset(0, 1 - t),
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28 * (1 - t))),
                child: ColoredBox(color: AppColors.white, child: child),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Faz o conteúdo surgir subindo um pouco (animações page-in / card-in do CSS).
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 350),
    this.offsetY = 8,
    this.curve = Curves.ease,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;
  final Curve curve;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = widget.curve.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, widget.offsetY * (1 - t)), child: child),
        );
      },
    );
  }
}

/// Círculo tracejado (raio de busca no mapa).
class DashedCirclePainter extends CustomPainter {
  const DashedCirclePainter({
    required this.color,
    required this.fill,
    this.strokeWidth = 1.5,
    this.dash = 5,
    this.gap = 4,
  });

  final Color color;
  final Color fill;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - strokeWidth / 2;
    canvas.drawCircle(center, size.width / 2, Paint()..color = fill);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final circumference = 2 * math.pi * radius;
    final count = (circumference / (dash + gap)).floor();
    if (count <= 0) return;
    final step = 2 * math.pi / count;
    final sweep = step * dash / (dash + gap);
    final rect = Rect.fromCircle(center: center, radius: radius);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, i * step, sweep, false, stroke);
    }
  }

  @override
  bool shouldRepaint(DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fill != fill || oldDelegate.strokeWidth != strokeWidth;
}

/// Mensagem de erro de um campo (texto vermelho pequeno).
class FieldErrorText extends StatelessWidget {
  const FieldErrorText(this.message, {super.key, this.top = 6});
  final String? message;
  final double top;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Text(text, style: ts(12, color: AppColors.error, lineHeight: 16)),
    );
  }
}

/// Aviso de sucesso ou erro em caixa colorida.
class MessageBanner extends StatelessWidget {
  const MessageBanner({super.key, required this.text, required this.ok});
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ok ? AppColors.okBg : AppColors.errorBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: ts(14, color: ok ? AppColors.teal : AppColors.error, lineHeight: 20)),
    );
  }
}
