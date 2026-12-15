import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/modo_tema.dart';

/// Modo escuro sem mexer em nenhuma tela: o app inteiro é desenhado como sempre
/// e depois passa por um filtro de cor que inverte a luminosidade e mantém os
/// tons (o azul-petróleo continua azul-petróleo, só mais claro). Fotos passam
/// pelo mesmo filtro uma vez antes, então voltam ao normal ([Fotografia]).

const double _lr = 0.2126, _lg = 0.7152, _lb = 0.0722;

// Inverte a luminosidade e mantém a cor. Aplicado duas vezes, devolve o original.
final List<double> _inverteLuz = <double>[
  1 - 2 * _lr, -2 * _lg, -2 * _lb, 0, 255, //
  -2 * _lr, 1 - 2 * _lg, -2 * _lb, 0, 255,
  -2 * _lr, -2 * _lg, 1 - 2 * _lb, 0, 255,
  0, 0, 0, 1, 0,
];

// Fundo escuro com um leve tom azul (em vez de preto puro) e texto claro suave.
const List<double> _minimo = <double>[0.05, 0.10, 0.13];
const List<double> _maximo = <double>[0.93, 0.95, 0.97];

final ColorFilter filtroEscuro = ColorFilter.matrix(_compor());
final ColorFilter _filtroFoto = ColorFilter.matrix(_inverteLuz);

List<double> _compor() {
  final List<double> m = List<double>.of(_inverteLuz);
  for (int linha = 0; linha < 3; linha++) {
    final double escala = _maximo[linha] - _minimo[linha];
    for (int col = 0; col < 4; col++) {
      m[linha * 5 + col] *= escala;
    }
    m[linha * 5 + 4] = m[linha * 5 + 4] * escala + 255 * _minimo[linha];
  }
  return m;
}

final GlobalKey _chaveApp = GlobalKey(debugLabel: 'app-tema');

/// Use em `MaterialApp.builder`.
Widget aplicarTema(BuildContext context, Widget? child) {
  final Widget app = KeyedSubtree(key: _chaveApp, child: child ?? const SizedBox());
  return ValueListenableBuilder<bool>(
    valueListenable: ModoTema.instance.escuro,
    builder: (BuildContext context, bool escuro, Widget? _) {
      SystemChrome.setSystemUIOverlayStyle(
        (escuro ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      );
      return escuro ? ColorFiltered(colorFilter: filtroEscuro, child: app) : app;
    },
  );
}

/// Envolva fotos e imagens que não devem mudar de cor no modo escuro.
class Fotografia extends StatelessWidget {
  const Fotografia({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ModoTema.instance.escuro,
      child: child,
      builder: (BuildContext context, bool escuro, Widget? filho) =>
          escuro ? ColorFiltered(colorFilter: _filtroFoto, child: filho) : filho!,
    );
  }
}
