import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repara_ai/widgets/common.dart';

void main() {
  testWidgets('o perfil sobe de baixo até cobrir a tela', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const chave = Key('perfil');
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: PerfilSobe(child: SizedBox.expand(key: chave)),
    ));

    // Começa fora da tela, embaixo.
    expect(tester.getTopLeft(find.byKey(chave)).dy, closeTo(800, 1));

    // No meio do caminho já subiu, mas ainda não chegou.
    await tester.pump(const Duration(milliseconds: 150));
    final meio = tester.getTopLeft(find.byKey(chave)).dy;
    expect(meio, lessThan(600));
    expect(meio, greaterThan(0));

    // Sobe sempre (nunca desce) até parar no topo.
    var anterior = meio;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final agora = tester.getTopLeft(find.byKey(chave)).dy;
      expect(agora, lessThanOrEqualTo(anterior));
      anterior = agora;
    }
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(chave)).dy, 0);
  });
}
