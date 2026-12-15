import 'package:flutter/material.dart';

import 'data/account_store.dart';
import 'screens/catalog/catalog_screen.dart';
import 'screens/login_screen.dart';
import 'screens/provider/provider_profile_gate.dart';
import 'screens/splash_screen.dart';

/// Os mesmos endereços do Make.
class AppRoutes {
  AppRoutes._();
  static const String inicio = '/';
  static const String entrar = '/prestador/entrar';
  static const String perfil = '/prestador/perfil';
  static const String catalogo = '/catalogo';
}

/// /prestador/entrar (primeira tela depois da abertura): quem tem perfil de prestador vai direto
/// para ele; quem só criou conta vai para o catálogo; os demais veem a tela de acesso. Com [criar]
/// ("Ser prestador"), quem não tem conta começa pelo construtor de perfil.
Widget entrarDestination({bool criar = false}) {
  final store = AccountStore.instance;
  if (criar || store.temPerfilDePrestador) return ProviderProfileGate(criar: criar);
  if (store.isProvider) return const CatalogScreen();
  return const LoginScreen();
}

Route<dynamic> onGenerateRoute(RouteSettings settings) {
  Widget page;
  switch (settings.name) {
    case AppRoutes.entrar:
      page = entrarDestination(criar: settings.arguments == 'criar');
      break;
    case AppRoutes.perfil:
      page = const ProviderProfileGate();
      break;
    case AppRoutes.catalogo:
      page = const CatalogScreen();
      break;
    case AppRoutes.inicio:
    default:
      page = const SplashScreen();
      break;
  }
  return MaterialPageRoute<void>(settings: settings, builder: (context) => page);
}

/// Volta para o catálogo: fecha a tela atual se houver uma por baixo, senão abre o catálogo.
void voltarAoCatalogo(BuildContext context) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop();
  } else {
    navigator.pushReplacementNamed(AppRoutes.catalogo);
  }
}

/// Depois de entrar ou criar a conta, o Make leva ao catálogo.
void irParaCatalogo(BuildContext context) {
  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.catalogo, (route) => false);
}

/// Ao sair da conta, o Make volta para o começo (abertura e tela de acesso).
void irParaInicio(BuildContext context) {
  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.inicio, (route) => false);
}
