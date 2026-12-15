import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repara_ai/data/documentos.dart';
import 'package:repara_ai/screens/catalog/galeria_documentos.dart';
import 'package:repara_ai/widgets/visualizador.dart';

void main() {
  test('tipos e situações vêm do texto do banco; o desconhecido cai num valor seguro', () {
    expect(TipoDocumento.de('GRADUACAO'), TipoDocumento.graduacao);
    expect(TipoDocumento.de('???'), TipoDocumento.outro);
    expect(TipoDocumento.de(null), TipoDocumento.outro);
    expect(SituacaoDocumento.de('APROVADO'), SituacaoDocumento.aprovado);
    expect(SituacaoDocumento.de('qualquer'), SituacaoDocumento.pendente);
    expect(kMaxDocumentos, 5);
  });

  test('extensaoDeImagem só devolve o que o servidor aceita', () {
    expect(extensaoDeImagem('foto.PNG'), 'png');
    expect(extensaoDeImagem('a.webp'), 'webp');
    expect(extensaoDeImagem('a.jpeg'), 'jpg');
    expect(extensaoDeImagem('a.heic'), 'jpg');
    expect(extensaoDeImagem('semponto'), 'jpg');
  });

  const docs = <DocumentoPro>[
    DocumentoPro(id: '1', tipo: TipoDocumento.certificado, titulo: 'Curso NR-10', url: 'http://localhost/a.jpg', descricao: 'Senai, 40 h'),
    DocumentoPro(id: '2', tipo: TipoDocumento.portfolio, titulo: 'Logotipo da padaria', url: 'http://localhost/b.jpg'),
  ];

  testWidgets('a galeria mostra título e tipo; tocar abre o visualizador com contador e legenda', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Padding(padding: EdgeInsets.all(16), child: GaleriaDocumentos(documentos: docs))),
    ));
    expect(find.text('Portfólio e certificados'), findsOneWidget);
    expect(find.text('Curso NR-10'), findsOneWidget);
    expect(find.text('Certificado'), findsOneWidget);
    expect(find.text('Portfólio'), findsOneWidget);

    await tester.tap(find.text('Logotipo da padaria'));
    await tester.pumpAndSettle();
    expect(find.text('2 de 2'), findsOneWidget);
    expect(find.text('Verificado pela equipe'), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);

    // deslizar volta ao primeiro item, com a descrição dele
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2'), findsOneWidget);
    expect(find.text('Senai, 40 h'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Fechar').last);
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('um item só não mostra contador', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => abrirVisualizador(context, const <ItemDeImagem>[
            ItemDeImagem(url: 'http://localhost/a.jpg', titulo: 'Único', aviso: 'Em análise'),
          ]),
          child: const Text('abrir'),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Único'), findsOneWidget);
    expect(find.text('Em análise'), findsOneWidget);
    expect(find.textContaining(' de '), findsNothing);
  });
}
