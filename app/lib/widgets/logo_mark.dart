import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Logo do Repara aí! (engrenagem + "R"). A engrenagem pode girar sozinha,
/// como na abertura e no botão "início" do Make.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 32, this.gearAngle = 0});

  final double size;

  /// Giro da engrenagem, em radianos.
  final double gearAngle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Transform.rotate(
            angle: gearAngle,
            child: SvgPicture.asset('assets/images/logo_gear.svg', width: size, height: size),
          ),
          SvgPicture.asset('assets/images/logo_center.svg', width: size, height: size),
        ],
      ),
    );
  }
}

/// Logo que dá um giro de 45° (250 ms) sempre que [spinSignal] muda.
class SpinningLogo extends StatefulWidget {
  const SpinningLogo({super.key, this.size = 32, this.spinSignal = 0, this.pressed = false});

  final double size;
  final int spinSignal;
  final bool pressed;

  @override
  State<SpinningLogo> createState() => _SpinningLogoState();
}

class _SpinningLogoState extends State<SpinningLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));

  @override
  void didUpdateWidget(SpinningLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spinSignal != widget.spinSignal) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: widget.pressed ? 0.94 : 1,
      duration: const Duration(milliseconds: 80),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOut.transform(_controller.value);
          // Ao terminar, volta a 0°: a engrenagem tem 8 dentes, então 45° e 0° são iguais.
          final angle = _controller.isAnimating ? t * math.pi / 4 : 0.0;
          return LogoMark(size: widget.size, gearAngle: angle);
        },
      ),
    );
  }
}
