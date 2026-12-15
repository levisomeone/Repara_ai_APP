// "Ser prestador" (construtor de perfil), recorte da foto, localidades e perfil do cliente.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repara_ai/data/account_store.dart';
import 'package:repara_ai/data/catalog_data.dart';
import 'package:repara_ai/screens/cliente_perfil_screen.dart';
import 'package:repara_ai/screens/provider/construtor_perfil.dart';
import 'package:repara_ai/screens/provider/onde_atende.dart';
import 'package:repara_ai/screens/provider/public_fields.dart';
import 'package:repara_ai/widgets/recortar_foto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uma imagem 400×200 (bem mais larga que alta) para testar o recorte.
Future<Uint8List> _imagemLarga() async {
  final gravador = ui.PictureRecorder();
  final tela = Canvas(gravador);
  tela.drawRect(const Rect.fromLTWH(0, 0, 400, 200), Paint()..color = const Color(0xFF0F5F73));
  tela.drawRect(const Rect.fromLTWH(0, 0, 200, 200), Paint()..color = const Color(0xFFF2B705));
  final imagem = await gravador.endRecording().toImage(400, 200);
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  return dados!.buffer.asUint8List();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AccountStore.instance.init();
    kLocalidadeTipo = <String, String>{};
  });

  group('dados', () {
    test('o perfil guarda onde atende e os lugares atendidos', () {
      final perfil = ProviderProfile(
        nomeCompleto: 'Ana',
        area: 'Digital',
        endereco: 'Rua A, 10',
        atende: <String>['Casas', 'Zona rural'],
        bairrosAtendidos: <String>['Centro', 'Sítio Barra Nova'],
        createdAt: '',
        updatedAt: '',
      );
      final volta = ProviderProfile.fromJson(perfil.toJson());
      expect(volta.atende, <String>['Casas', 'Zona rural']);
      expect(volta.bairrosAtendidos, <String>['Centro', 'Sítio Barra Nova']);
      // perfil salvo antes desta versão não traz os campos
      expect(ProviderProfile.fromJson(<String, dynamic>{}).atende, isEmpty);
    });

    test('os dados do cliente vão e voltam, com a foto', () {
      final cliente = ClientProfile(nome: 'João', bairro: 'Centro', foto: Uint8List.fromList(<int>[1, 2, 3]));
      final volta = ClientProfile.fromJson(cliente.toJson());
      expect(volta.nome, 'João');
      expect(volta.bairro, 'Centro');
      expect(volta.foto, <int>[1, 2, 3]);
      expect(const ClientProfile().vazio, isTrue);
      expect(ClientProfile.fromJson(<String, dynamic>{'foto': '%%%'}).foto, isNull);
    });

    test('as localidades se separam em bairros, distritos e sítios; o que não tem tipo é bairro', () {
      kLocalidadeTipo = <String, String>{'Centro': 'BAIRRO', 'Distrito X': 'DISTRITO', 'Sítio Y': 'SITIO'};
      final grupos = localidadesAgrupadas(<String>['Centro', 'Sítio Y', 'Distrito X', 'Sem tipo']);
      expect(grupos.map((g) => g.$1), <String>['Bairros', 'Distritos', 'Sítios e zona rural']);
      expect(grupos.first.$2, <String>['Centro', 'Sem tipo']);
      expect(localidadesAgrupadas(<String>[]), isEmpty);
    });
  });

  group('recorte da foto', () {
    Future<void> abrir(WidgetTester tester, Uint8List imagem, void Function(Uint8List?) aoFechar) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => aoFechar(await recortarFoto(context, imagem, tamanho: 256)),
            child: const Text('abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pump();
      // a imagem é aberta de forma assíncrona
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('usar a foto devolve um PNG quadrado do tamanho pedido', (tester) async {
      final imagem = (await tester.runAsync(_imagemLarga))!;
      Uint8List? resultado;
      var fechou = false;
      await abrir(tester, imagem, (r) {
        resultado = r;
        fechou = true;
      });
      expect(find.text('Ajuste sua foto'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);

      await tester.tap(find.text('Usar esta foto'));
      await tester.pump();
      // gerar a imagem precisa de tempo real; o "Recortando…" gira sem parar, então não dá para esperar "assentar"
      for (var i = 0; i < 20 && !fechou; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(fechou, isTrue);
      expect(resultado, isNotNull);

      final decodificada = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(resultado!);
        return (await codec.getNextFrame()).image;
      }))!;
      expect(decodificada.width, 256);
      expect(decodificada.height, 256);
    });

    testWidgets('cancelar não devolve nada', (tester) async {
      final imagem = (await tester.runAsync(_imagemLarga))!;
      Uint8List? resultado = Uint8List(1);
      var fechou = false;
      await abrir(tester, imagem, (r) {
        resultado = r;
        fechou = true;
      });
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(fechou, isTrue);
      expect(resultado, isNull);
    });

    testWidgets('um arquivo que não é imagem mostra aviso e não deixa usar', (tester) async {
      await abrir(tester, Uint8List.fromList(<int>[1, 2, 3]), (_) {});
      expect(find.textContaining('Não foi possível abrir esta imagem'), findsOneWidget);
    });
  });

  group('onde atende', () {
    Future<CamposPublicosController> montar(WidgetTester tester) async {
      tester.view.physicalSize = const Size(600, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = CamposPublicosController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OndeAtendeCampos(controller: c, onChanged: () {}, mostrarErros: true, exigirAtende: true),
          ),
        ),
      ));
      return c;
    }

    testWidgets('marca casas, comércios e zona rural; no cadastro novo exige ao menos um', (tester) async {
      final c = await montar(tester);
      expect(find.text('Marque pelo menos um lugar onde você atende.'), findsOneWidget);
      await tester.tap(find.text('Zona rural'));
      await tester.pump();
      expect(c.atende, <String>{'Zona rural'});
      expect(find.text('Marque pelo menos um lugar onde você atende.'), findsNothing);
      await tester.tap(find.text('Zona rural'));
      await tester.pump();
      expect(c.atende, isEmpty);
    });

    testWidgets('lugar fora da lista entra uma vez só e pode ser tirado', (tester) async {
      final c = await montar(tester);
      Future<void> adicionar(String nome) async {
        await tester.enterText(find.byType(TextField).last, nome);
        await tester.pump();
        await tester.tap(find.text('Adicionar'));
        await tester.pump();
      }

      await adicionar('Sítio Barra Nova');
      expect(c.bairrosAtendidos, <String>['Sítio Barra Nova']);
      await adicionar('sitio barra nova');
      expect(find.text('Este lugar já está na lista.'), findsOneWidget);
      expect(c.bairrosAtendidos, hasLength(1));

      // nome que já existe na lista do app usa a grafia dela
      final conhecido = kBairros.first;
      await adicionar(conhecido.toUpperCase());
      expect(c.bairrosAtendidos, <String>['Sítio Barra Nova', conhecido]);

      await tester.tap(find.text('Sítio Barra Nova'));
      await tester.pump();
      expect(c.bairrosAtendidos, <String>[conhecido]);
    });

    testWidgets('o limite de 20 lugares vale também para o que se digita', (tester) async {
      final c = await montar(tester);
      c.bairrosAtendidos = List<String>.generate(kMaxBairrosAtendidos, (i) => 'Local $i');
      await tester.enterText(find.byType(TextField).last, 'Mais um');
      await tester.pump();
      await tester.tap(find.text('Adicionar'));
      await tester.pump();
      expect(c.bairrosAtendidos, hasLength(kMaxBairrosAtendidos));
      expect(find.textContaining('até $kMaxBairrosAtendidos lugares'), findsOneWidget);
    });
  });

  group('Ser prestador', () {
    testWidgets('sem servidor são 4 etapas e não avança com a primeira vazia', (tester) async {
      tester.view.physicalSize = const Size(600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: ConstrutorPerfilScreen(onConcluido: () {})));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Etapa 1 de 4 · Foto e dados'), findsOneWidget);
      expect(find.text('Escolher foto'), findsWidgets);

      await tester.tap(find.text('Continuar'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Revise os campos destacados para continuar.'), findsOneWidget);
      expect(find.text('Escolha uma foto de perfil.'), findsOneWidget);
      expect(find.text('Informe seu nome completo.'), findsOneWidget);
      expect(find.text('Etapa 1 de 4 · Foto e dados'), findsOneWidget);
    });
  });

  group('configuração de perfil do cliente', () {
    testWidgets('salvar guarda nome e bairro no aparelho; sem mudança o botão fica desligado', (tester) async {
      tester.view.physicalSize = const Size(600, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ClientePerfilScreen()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Configuração de perfil'), findsOneWidget);
      expect(find.textContaining('ficam só neste aparelho'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '  João   Teste ');
      await tester.pump();
      await tester.tap(find.text(kBairros.first));
      await tester.pump();
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      final salvo = AccountStore.instance.cliente.value;
      expect(salvo.nome, 'João Teste');
      expect(salvo.bairro, kBairros.first);
      expect(salvo.foto, isNull);

      // fica gravado: um novo carregamento enxerga os mesmos dados
      await AccountStore.instance.init();
      expect(AccountStore.instance.cliente.value.nome, 'João Teste');
    });
  });
}
