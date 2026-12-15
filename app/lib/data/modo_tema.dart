import 'package:flutter/foundation.dart';

/// Modo claro/escuro do app. O app sempre abre no claro; a pessoa pode trocar
/// para o escuro pelo botão do catálogo, e a troca vale até fechar o app.
class ModoTema {
  ModoTema._();
  static final ModoTema instance = ModoTema._();

  final ValueNotifier<bool> escuro = ValueNotifier<bool>(false);

  Future<void> init() async {
    escuro.value = false;
  }

  Future<void> alternar() async {
    escuro.value = !escuro.value;
  }
}
