// Abre o app para testes: liga a extensão do Flutter Driver (para tocar, digitar e
// tirar prints pelas ferramentas do Dart) e mostra o app num quadro do tamanho de
// um celular (390 × 844), mesmo quando ele roda no navegador do computador.
// Não muda nada no app de verdade: o app normal continua sendo o lib/main.dart.
//
// Uso: flutter run -d edge -t test_driver/app.dart
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_driver/driver_extension.dart';
import 'package:repara_ai/data/account_store.dart';
import 'package:repara_ai/data/modo_tema.dart';
import 'package:repara_ai/main.dart';

Future<void> main() async {
  // Sem a emulação de texto: com ela ligada o Flutter Driver troca o teclado real por
  // um teclado simulado, e nada do que se digita no navegador chega nos campos.
  enableFlutterDriverExtension(enableTextEntryEmulation: false);
  await AccountStore.instance.init();
  await ModoTema.instance.init();
  AccountStore.instance.registrarEvento('ABERTURA_APP');
  await AppAssets.init();
  runApp(const _MolduraCelular(child: ReparaAiApp()));
}

class _MolduraCelular extends StatelessWidget {
  const _MolduraCelular({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData base = MediaQueryData.fromView(View.of(context));
    return ColoredBox(
      color: const Color(0xFF26323A),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints limites) {
          final Size tamanho = Size(
            math.min(390, limites.maxWidth),
            math.min(844, limites.maxHeight),
          );
          return Center(
            child: SizedBox.fromSize(
              size: tamanho,
              child: MediaQuery(
                data: base.copyWith(
                  size: tamanho,
                  padding: EdgeInsets.zero,
                  viewPadding: EdgeInsets.zero,
                  viewInsets: EdgeInsets.zero,
                ),
                child: ClipRect(child: child),
              ),
            ),
          );
        },
      ),
    );
  }
}
