// Confere o que o app envia ao Supabase, com um servidor simulado dentro do teste.
// Não substitui um teste contra o projeto real.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:repara_ai/data/backend.dart';
import 'package:repara_ai/data/documentos.dart';
import 'package:repara_ai/data/models.dart';
import 'package:repara_ai/data/profile.dart';
import 'package:supabase/supabase.dart';

const String _uid = '11111111-1111-1111-1111-111111111111';

class _Servidor {
  final List<http.Request> pedidos = <http.Request>[];

  /// Resposta forçada para um caminho (para testar erros).
  final Map<String, http.Response> forcadas = <String, http.Response>{};

  http.Response _json(Object? corpo, [int status = 200]) => http.Response(
        jsonEncode(corpo),
        status,
        headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
      );

  Future<http.Response> responder(http.Request r) async {
    pedidos.add(r);
    final resposta = _responder(r);
    // O cliente do banco lê o pedido de volta a partir da resposta.
    return http.Response.bytes(resposta.bodyBytes, resposta.statusCode, headers: resposta.headers, request: r);
  }

  http.Response _responder(http.Request r) {
    final caminho = r.url.path;
    if (forcadas.containsKey(caminho)) return forcadas[caminho]!;
    if (caminho == '/auth/v1/signup' || caminho == '/auth/v1/token') {
      final email = (jsonDecode(r.body) as Map<String, dynamic>)['email'] as String;
      final expira = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
      return _json(<String, dynamic>{
        'access_token': '${b64(<String, String>{'alg': 'HS256'})}.${b64(<String, Object>{'sub': _uid, 'exp': expira})}.x',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'r',
        'user': <String, dynamic>{
          'id': _uid,
          'aud': 'authenticated',
          'email': email,
          'created_at': '2026-12-13T00:00:00Z',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{'nome': 'José da Silva'},
        },
      });
    }
    if (r.method == 'POST' && caminho.startsWith('/storage/v1/object/documentos/')) {
      return _json(<String, String>{'Key': 'documentos${caminho.substring('/storage/v1/object/documentos'.length)}'});
    }
    switch (caminho) {
      case '/storage/v1/object/list/avatares':
        return _json(<Object>[
          <String, Object>{'name': 'velha.jpg'},
          <String, Object>{'name': 'atual.jpg'},
        ]);
      case '/storage/v1/object/avatares':
        return _json(<Object>[]);
      case '/storage/v1/object/list/documentos':
        return _json(<Object>[
          <String, Object>{'name': 'doc_1.jpg'},
        ]);
      case '/storage/v1/object/documentos':
        return _json(<Object>[]);
      case '/storage/v1/object/sign/documentos':
        final caminhos = ((jsonDecode(r.body) as Map<String, dynamic>)['paths'] as List<dynamic>).cast<String>();
        return _json(<Object>[
          for (final c in caminhos)
            c.contains('sumiu')
                ? <String, Object?>{'path': c, 'signedURL': null, 'error': 'Object not found'}
                : <String, Object>{'path': c, 'signedURL': '/object/sign/documentos/$c?token=t'},
        ]);
      case '/rest/v1/rpc/documentos_do_prestador':
        return _json(<Object>[
          <String, Object?>{
            'id': 'd1',
            'tipo': 'CERTIFICADO',
            'titulo': 'Curso NR-10',
            'descricao': 'Senai',
            'arquivo_path': '$_uid/a.jpg',
            'criado_em': '2026-12-15T00:00:00Z',
          },
          <String, Object?>{
            'id': 'd2',
            'tipo': 'PORTFOLIO',
            'titulo': 'Arquivo que sumiu',
            'descricao': null,
            'arquivo_path': '$_uid/sumiu.jpg',
            'criado_em': '2026-12-15T00:00:00Z',
          },
        ]);
      case '/rest/v1/rpc/obter_prestador':
        return _json(<Object>[
          <String, Object?>{
            'sobre': 'Faço instalações.',
            'whatsapp': '5588999990000',
            'qualificacoes': <String>['Técnico em eletrotécnica'],
            'atende': <String>['Casas'],
            'bairros_atendidos': <String>['Centro'],
          },
        ]);
      case '/rest/v1/documentos_prestador':
        if (r.method == 'GET') {
          return _json(<Object>[
            <String, Object?>{
              'id': 'd9',
              'tipo': 'GRADUACAO',
              'titulo': 'Técnico',
              'descricao': null,
              'arquivo_path': '$_uid/b.jpg',
              'status': 'REJEITADO',
              'motivo_rejeicao': 'Imagem desfocada',
            },
          ]);
        }
        return http.Response('', 201);
      case '/rest/v1/categorias':
        return _json(<Object>[
          <String, Object>{'id': 1, 'slug': 'eletrica', 'nome': 'Elétrica', 'icone': 'zap'},
        ]);
      case '/rest/v1/localidades':
        return _json(<Object>[
          <String, Object?>{'id': 7, 'nome': 'Centro', 'latitude': -6.09, 'longitude': -39.45},
          <String, Object?>{'id': 8, 'nome': 'Cohab', 'latitude': null, 'longitude': null},
        ]);
      case '/rest/v1/servicos':
        return _json(<Object>[
          <String, Object>{'nome': 'Instalação de tomadas', 'categoria_id': 1},
        ]);
      case '/rest/v1/rpc/versao_termo_vigente':
        return _json('2026-12');
      case '/rest/v1/rpc/buscar_prestadores':
        return _json(<Object>[
          <String, Object?>{
            'id': 'abc',
            'nome_exibicao': 'Zé Elétrica',
            'profissao': 'Eletricista',
            'destaque': null,
            'categoria_slug': 'eletrica',
            'categoria_nome': 'Elétrica',
            'bairro': null,
            'servicos': <String>['Instalação de tomadas'],
            'avatar_path': '$_uid/foto.jpg',
            'verificado': true,
            'mei': false,
            'distancia_km': 0.3,
          },
        ]);
      case '/rest/v1/prestadores':
        if (r.method == 'GET' && r.url.queryParameters['select'] == 'id') return _json(<String, Object>{'id': 'p1'});
        return r.method == 'GET' ? _json(<Object>[]) : http.Response('', 201);
    }
    return _json(<String, String>{'message': 'não simulado: $caminho'}, 404);
  }
}

void main() {
  late _Servidor servidor;
  late Backend backend;

  setUp(() {
    servidor = _Servidor();
    backend = Backend(
      SupabaseClient(
        'https://teste.supabase.co',
        'sb_publishable_teste',
        httpClient: MockClient(servidor.responder),
        authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
      ),
      loginDomain: 'cpf.teste.app',
    );
  });

  ProviderProfile perfil({bool mapa = false}) => ProviderProfile(
        nomeCompleto: 'José da Silva',
        area: 'Elétrica',
        endereco: 'Rua A, 10',
        bairroBase: 'Centro',
        sobre: 'Trabalho com instalações.',
        whatsapp: '88999990000',
        profissao: 'Eletricista',
        servicos: <String>['Instalação de tomadas'],
        mostrarNoMapa: mapa,
        latitude: -6.1,
        longitude: -39.46,
        createdAt: '',
        updatedAt: '',
      );

  Map<String, dynamic> corpoDoEnvio(String caminho, [String metodo = 'POST']) =>
      jsonDecode(servidor.pedidos.lastWhere((r) => r.url.path == caminho && r.method == metodo).body)
          as Map<String, dynamic>;

  test('o CPF vira o e-mail interno de login', () async {
    await backend.entrar('52998224725', 'senha-forte');
    expect(corpoDoEnvio('/auth/v1/token')['email'], '52998224725@cpf.teste.app');
    expect(backend.documento, '52998224725');
    expect(backend.userId, _uid);
  });

  test('catálogo: converte a linha do banco, com foto e distância', () async {
    final lista = await backend.buscarPrestadores(lat: -6.09, lng: -39.45);
    expect(corpoDoEnvio('/rest/v1/rpc/buscar_prestadores')['p_lat'], -6.09);
    final p = lista.single;
    expect(p.name, 'Zé Elétrica');
    expect(p.district, 'Acopiara');
    expect(p.distance, 0.3);
    expect(p.photoUrl, 'https://teste.supabase.co/storage/v1/object/public/avatares/$_uid/foto.jpg');
  });

  test('cadastro envia CPF, 55 no WhatsApp e o termo; sem mapa não envia posição', () async {
    await backend.entrar('52998224725', 'senha-forte');
    await backend.criarPerfil(perfil());
    final envio = corpoDoEnvio('/rest/v1/prestadores');
    expect(envio['user_id'], _uid);
    expect(envio['cpf_cnpj'], '52998224725');
    expect(envio['whatsapp'], '5588999990000');
    expect(envio['categoria_id'], 1);
    expect(envio['localidade_id'], 7);
    expect(envio['aceite_lgpd_versao'], '2026-12');
    expect(envio['latitude'], isNull);
    expect(envio['longitude'], isNull);
    expect(envio.containsKey('status'), isFalse);
    expect(envio.containsKey('verificado'), isFalse);
  });

  test('onde atende: só vão as opções que o banco aceita e no máximo 20 lugares', () async {
    await backend.entrar('52998224725', 'senha-forte');
    await backend.criarPerfil(perfil()
      ..atende = <String>['Zona rural', 'Casas', 'Inventado']
      ..bairrosAtendidos = List<String>.generate(25, (i) => 'Lugar $i'));
    final envio = corpoDoEnvio('/rest/v1/prestadores');
    expect(envio['atende'], <String>['Casas', 'Zona rural']);
    expect((envio['bairros_atendidos'] as List<dynamic>), hasLength(20));
    expect((envio['bairros_atendidos'] as List<dynamic>).first, 'Lugar 0');
  });

  test('edição com mapa ligado envia a posição e não mexe no CPF nem no termo', () async {
    await backend.entrar('52998224725', 'senha-forte');
    await backend.atualizarPerfil(perfil(mapa: true));
    final envio = corpoDoEnvio('/rest/v1/prestadores', 'PATCH');
    expect(envio['latitude'], -6.1);
    expect(envio['mostrar_no_mapa'], isTrue);
    expect(envio.containsKey('cpf_cnpj'), isFalse);
    expect(envio.containsKey('aceite_lgpd_versao'), isFalse);
  });

  test('excluir o perfil apaga fotos e documentos antes', () async {
    await backend.entrar('52998224725', 'senha-forte');
    await backend.excluirPerfil();
    final apagar = corpoDoEnvio('/storage/v1/object/avatares', 'DELETE');
    expect(apagar['prefixes'], <String>['$_uid/velha.jpg', '$_uid/atual.jpg']);
    expect(corpoDoEnvio('/storage/v1/object/documentos', 'DELETE')['prefixes'], <String>['$_uid/doc_1.jpg']);
    final ordem = servidor.pedidos.where((r) => r.method == 'DELETE').map((r) => r.url.path).toList();
    expect(ordem, <String>[
      '/storage/v1/object/avatares',
      '/storage/v1/object/documentos',
      '/rest/v1/prestadores',
    ]);
  });

  group('portfólio e certificados', () {
    final bytes = Uint8List.fromList(<int>[1, 2, 3]);

    test('o perfil traz só os itens que têm arquivo, com endereço assinado', () async {
      final base = Pro(
        id: 'abc', name: 'Zé', full: '', job: 'Eletricista', area: 'Elétrica', district: 'Centro',
        distance: null, verified: true, services: const <String>[], terms: '',
      );
      final completo = (await backend.detalhar(base))!;
      expect(corpoDoEnvio('/rest/v1/rpc/documentos_do_prestador')['p_id'], 'abc');
      expect(completo.qualifications, <String>['Técnico em eletrotécnica']);
      final doc = completo.documentos.single; // o "sumiu" não tem arquivo e fica de fora
      expect(doc.titulo, 'Curso NR-10');
      expect(doc.tipo, TipoDocumento.certificado);
      expect(doc.descricao, 'Senai');
      expect(doc.url, 'https://teste.supabase.co/storage/v1/object/sign/documentos/$_uid/a.jpg?token=t');
    });

    test('meus itens trazem situação e motivo da recusa', () async {
      await backend.entrar('52998224725', 'senha-forte');
      final itens = await backend.meusDocumentos();
      expect(itens.single.situacao, SituacaoDocumento.rejeitado);
      expect(itens.single.motivo, 'Imagem desfocada');
      expect(itens.single.url, contains('/object/sign/documentos/$_uid/b.jpg'));
    });

    test('enviar sobe o arquivo na própria pasta e cria o item sem status (o banco decide)', () async {
      await backend.entrar('52998224725', 'senha-forte');
      await backend.enviarDocumento(
        bytes: bytes,
        extensao: 'png',
        tipo: TipoDocumento.graduacao,
        titulo: '  Técnico em eletrotécnica ',
        descricao: '   ',
      );
      final envio = corpoDoEnvio('/rest/v1/documentos_prestador');
      expect(envio['prestador_id'], 'p1');
      expect(envio['tipo'], 'GRADUACAO');
      expect(envio['titulo'], 'Técnico em eletrotécnica');
      expect(envio['descricao'], isNull);
      expect(envio['arquivo_path'] as String, startsWith('$_uid/doc_'));
      expect(envio['arquivo_path'] as String, endsWith('.png'));
      expect(envio.containsKey('status'), isFalse);
      expect(servidor.pedidos.any((r) => r.method == 'POST' && r.url.path.startsWith('/storage/v1/object/documentos/$_uid/')),
          isTrue);
    });

    test('se o banco recusar (ex.: já são 5), o arquivo enviado é apagado', () async {
      await backend.entrar('52998224725', 'senha-forte');
      servidor.forcadas['/rest/v1/documentos_prestador'] = http.Response(
        jsonEncode(<String, String>{'code': 'P0001', 'message': 'Cada perfil pode ter até 5 itens. Apague um para enviar outro.'}),
        400,
        headers: <String, String>{'content-type': 'application/json'},
      );
      await expectLater(
        backend.enviarDocumento(bytes: bytes, extensao: 'jpg', tipo: TipoDocumento.outro, titulo: 'Qualquer'),
        throwsA(predicate((Object e) => traduzirErro(e) == 'Cada perfil pode ter até 5 itens. Apague um para enviar outro.')),
      );
      final apagado = corpoDoEnvio('/storage/v1/object/documentos', 'DELETE')['prefixes'] as List<dynamic>;
      expect(apagado.single as String, startsWith('$_uid/doc_'));
    });

    test('imagem acima de 3 MB nem sai do aparelho', () async {
      await backend.entrar('52998224725', 'senha-forte');
      await expectLater(
        backend.enviarDocumento(
          bytes: Uint8List(kMaxBytesDocumento + 1),
          extensao: 'jpg',
          tipo: TipoDocumento.outro,
          titulo: 'Grande',
        ),
        throwsA(isA<BackendException>()),
      );
      expect(servidor.pedidos.where((r) => r.url.path.startsWith('/storage/v1/object/documentos')), isEmpty);
    });

    test('apagar remove o item e depois o arquivo', () async {
      await backend.entrar('52998224725', 'senha-forte');
      final item = (await backend.meusDocumentos()).single;
      await backend.apagarDocumento(item);
      final ordem = servidor.pedidos.where((r) => r.method == 'DELETE').map((r) => r.url.path).toList();
      expect(ordem, <String>['/rest/v1/documentos_prestador', '/storage/v1/object/documentos']);
      expect(corpoDoEnvio('/storage/v1/object/documentos', 'DELETE')['prefixes'], <String>['$_uid/b.jpg']);
    });
  });

  test('trocar a foto apaga só as anteriores', () async {
    await backend.entrar('52998224725', 'senha-forte');
    await backend.atualizarPerfil(perfil()..avatarPath = '$_uid/atual.jpg');
    expect(corpoDoEnvio('/storage/v1/object/avatares', 'DELETE')['prefixes'], <String>['$_uid/velha.jpg']);
  });

  test('erros do servidor viram mensagens em português', () async {
    servidor.forcadas['/auth/v1/token'] = http.Response(
      jsonEncode(<String, Object>{'error_code': 'invalid_credentials', 'msg': 'Invalid login credentials'}),
      400,
      headers: <String, String>{'content-type': 'application/json'},
    );
    await expectLater(
      backend.entrar('52998224725', 'errada'),
      throwsA(predicate((Object e) => traduzirErro(e) == 'CPF/CNPJ ou senha incorretos.')),
    );
    expect(
      traduzirErro(const PostgrestException(
        message: 'duplicate key value violates unique constraint "prestadores_whatsapp_unico"',
        code: '23505',
      )),
      'Este WhatsApp já está em outro perfil.',
    );
  });
}
