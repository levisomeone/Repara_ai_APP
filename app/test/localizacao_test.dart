// O que acontece ao tocar em "Permitir localização" em cada situação do celular.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:repara_ai/data/models.dart';
import 'package:repara_ai/screens/catalog/location_panel.dart';

class _GpsFalso extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  _GpsFalso({required this.permissao, this.ligado = false});
  LocationPermission permissao;
  bool ligado;
  int abriuLocalizacao = 0;
  int abriuApp = 0;
  int pediuPosicao = 0;

  @override
  Future<LocationPermission> checkPermission() async => permissao;

  @override
  Future<LocationPermission> requestPermission() async => permissao;

  @override
  Future<bool> isLocationServiceEnabled() async => ligado;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    pediuPosicao++; // no Android é isto que abre a janela "Ativar a localização?"
    throw const LocationServiceDisabledException();
  }

  @override
  Future<bool> openLocationSettings() async {
    abriuLocalizacao++;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    abriuApp++;
    return true;
  }
}

Future<void> _abrirPainelETocar(WidgetTester tester) async {
  // A fonte de teste desenha cada letra como um quadrado, bem mais larga que a real.
  tester.view.physicalSize = const Size(600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Stack(
        children: <Widget>[
          LocationPanel(
            atual: null,
            onAplicar: (Localizacao local, Object? monitor) {},
            onFechar: () {},
            onPausar: () {},
          ),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Usar minha localização atual'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Permitir localização'));
  // O painel mostra "Encontrando você..." por pelo menos 700 ms.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('GPS desligado: pede para ligar e abre as configurações', (tester) async {
    final gps = _GpsFalso(permissao: LocationPermission.whileInUse);
    GeolocatorPlatform.instance = gps;
    await _abrirPainelETocar(tester);
    expect(gps.pediuPosicao, 1);
    expect(find.textContaining('A localização do celular está desligada'), findsOneWidget);
    await tester.ensureVisible(find.text('Ligar localização'));
    await tester.tap(find.text('Ligar localização'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(gps.abriuLocalizacao, 1);
  });

  testWidgets('permissão bloqueada: leva às configurações do app', (tester) async {
    final gps = _GpsFalso(permissao: LocationPermission.deniedForever, ligado: true);
    GeolocatorPlatform.instance = gps;
    await _abrirPainelETocar(tester);
    await tester.ensureVisible(find.text('Abrir configurações'));
    await tester.tap(find.text('Abrir configurações'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(gps.abriuApp, 1);
  });

  testWidgets('permissão negada: avisa e oferece tentar de novo', (tester) async {
    GeolocatorPlatform.instance = _GpsFalso(permissao: LocationPermission.denied, ligado: true);
    await _abrirPainelETocar(tester);
    expect(find.textContaining('Permissão negada'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsOneWidget);
  });
}
