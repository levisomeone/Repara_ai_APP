// O botão de salvar precisa continuar na tela depois que o teclado é fechado,
// mesmo com o campo ainda selecionado (é o que acontece no Android).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repara_ai/data/account_store.dart';
import 'package:repara_ai/screens/provider/profile_edit_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('salvar perfil só some com o teclado aberto', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AccountStore.instance.init();
    tester.view.physicalSize = const Size(600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: ProfileEditScreen(
        documento: '52998224725',
        profile: ProviderProfile(
          nomeCompleto: 'José da Silva',
          area: 'Elétrica',
          endereco: 'Rua A, 10',
          sobre: 'Trabalho com instalações.',
          createdAt: '',
          updatedAt: '',
        ),
        onRemoved: () {},
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Salvar perfil'), findsOneWidget);

    await tester.ensureVisible(find.byType(TextField).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(TextField).first);
    await tester.pump(const Duration(milliseconds: 300));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Salvar perfil'), findsNothing);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Salvar perfil'), findsOneWidget);
  });
}
