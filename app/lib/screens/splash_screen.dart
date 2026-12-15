import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme.dart';
import '../widgets/logo_mark.dart';

/// Abertura do app (app-entry.tsx): o logo entra, a engrenagem gira, aparecem o nome
/// e a frase, tudo some e o app segue para a tela de acesso.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const double _total = 2000;

  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))
    ..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2000), _seguir);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _seguir() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: AppRoutes.entrar),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) => entrarDestination(),
      ),
    );
  }

  /// Progresso (0 a 1) de um trecho da animação, em milissegundos.
  double _trecho(double agora, double inicio, double duracao, [Curve curva = Curves.linear]) {
    final t = ((agora - inicio) / duracao).clamp(0.0, 1.0).toDouble();
    return curva.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final agora = _controller.value * _total;
          final entrada = _trecho(agora, 0, 450, Curves.easeOut);
          final giro = _trecho(agora, 300, 700, Curves.easeInOut);
          final nome = _trecho(agora, 400, 300, Curves.easeOut);
          final frase = _trecho(agora, 600, 250);
          final saidaFundo = 1 - _trecho(agora, 1500, 500, Curves.easeInOut);
          final saidaTexto = 1 - _trecho(agora, 1500, 150);
          return Stack(
            children: <Widget>[
              Positioned(
                left: size.width / 2 - 64,
                top: size.height / 2 - 54 - 64,
                child: Opacity(
                  opacity: entrada * saidaFundo,
                  child: Transform.scale(
                    scale: 0.85 + 0.15 * entrada,
                    child: LogoMark(size: 128, gearAngle: giro * math.pi / 4),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: size.height / 2 + 30,
                child: Opacity(
                  opacity: saidaTexto * saidaFundo,
                  child: Column(
                    children: <Widget>[
                      Opacity(
                        opacity: nome,
                        child: Transform.translate(
                          offset: Offset(0, 8 * (1 - nome)),
                          child: Text.rich(
                            TextSpan(
                              text: 'Repara ',
                              style: ts(32, weight: FontWeight.w700, color: AppColors.brand, lineHeight: 40),
                              children: <InlineSpan>[
                                TextSpan(
                                  text: 'aí!',
                                  style: ts(32, weight: FontWeight.w700, color: AppColors.teal, lineHeight: 40),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Opacity(
                        opacity: frase,
                        child: Text(
                          'O quebra-galho digital de Acopiara',
                          textAlign: TextAlign.center,
                          style: ts(14, color: AppColors.secondary, lineHeight: 22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
