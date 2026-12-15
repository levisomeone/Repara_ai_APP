import 'dart:typed_data';

import 'package:supabase/supabase.dart';

import 'catalog_data.dart';
import 'documentos.dart';
import 'models.dart';
import 'profile.dart';

/// Erro já escrito em português, pronto para mostrar na tela.
class BackendException implements Exception {
  const BackendException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Traduz os erros do Supabase. As mensagens do próprio banco (P0001 e as de
/// permissão que escrevemos nas migrações) já vêm em português.
String traduzirErro(Object erro) {
  if (erro is BackendException) return erro.message;
  if (erro is AuthException) {
    final m = erro.message.toLowerCase();
    if (m.contains('invalid login')) return 'CPF/CNPJ ou senha incorretos.';
    if (m.contains('already registered') || erro.code == 'user_already_exists') {
      return 'Já existe uma conta com este CPF/CNPJ.';
    }
    if (erro.code == 'email_address_invalid') {
      return 'O servidor recusou o e-mail interno de login. Troque LOGIN_DOMAIN na configuração.';
    }
    if (m.contains('rate limit')) return 'Muitas tentativas. Aguarde um pouco e tente de novo.';
    if (m.contains('password')) return 'Use uma senha mais forte, com pelo menos 8 caracteres.';
  }
  if (erro is PostgrestException) {
    if (erro.code == '23505') {
      final texto = '${erro.message} ${erro.details}';
      if (texto.contains('whatsapp')) return 'Este WhatsApp já está em outro perfil.';
      if (texto.contains('cpf_cnpj')) return 'Já existe um perfil com este CPF/CNPJ.';
      return 'Este cadastro já existe.';
    }
    if (erro.code == 'P0001' || erro.message.contains('Repara')) return erro.message;
    if (erro.code == '23514') return 'Algum campo está fora do formato aceito. Revise e tente de novo.';
    if (erro.code == '42501') return 'Sua conta não tem permissão para isso.';
  }
  if (erro is StorageException) return 'Não foi possível enviar o arquivo. Tente uma imagem menor.';
  return 'Não foi possível falar com o servidor. Verifique sua internet.';
}

class Categoria {
  const Categoria({required this.id, required this.slug, required this.nome, required this.icone});
  final int id;
  final String slug;
  final String nome;
  final String icone;
}

class Localidade {
  const Localidade({required this.id, required this.nome, this.tipo = 'BAIRRO', this.ponto});
  final int id;
  final String nome;

  /// BAIRRO, DISTRITO ou SITIO (zona rural).
  final String tipo;
  final Ponto? ponto;
}

/// Listas que o painel administrativo controla.
class Referencias {
  const Referencias({required this.categorias, required this.localidades, required this.servicosPorArea});
  final List<Categoria> categorias;
  final List<Localidade> localidades;
  final Map<String, List<String>> servicosPorArea;
}

List<String> _textos(Object? valor) => (valor as List<dynamic>?)?.whereType<String>().toList() ?? <String>[];

/// Todas as conversas do app com o Supabase. Não depende do Flutter, para
/// poder ser testada sem tela.
class Backend {
  Backend(this.client, {required this.loginDomain});

  final SupabaseClient client;
  final String loginDomain;

  Referencias? _referencias;

  String? get userId => client.auth.currentUser?.id;

  /// O CPF/CNPJ de quem está logado (a parte antes do @ do e-mail interno).
  String? get documento {
    final email = client.auth.currentUser?.email;
    if (email == null) return null;
    final partes = email.split('@');
    return partes.length == 2 && RegExp(r'^(\d{11}|\d{14})$').hasMatch(partes.first) ? partes.first : null;
  }

  String dadoDaConta(String chave) => client.auth.currentUser?.userMetadata?[chave] as String? ?? '';

  String? urlDaFoto(String? caminho) =>
      caminho == null || caminho.isEmpty ? null : client.storage.from('avatares').getPublicUrl(caminho);

  // ------------------------------------------------------------------ Listas
  Future<Referencias> carregarReferencias({bool recarregar = false}) async {
    final guardado = _referencias;
    if (guardado != null && !recarregar) return guardado;
    final categorias = await client.from('categorias').select('id, slug, nome, icone').eq('ativo', true).order('ordem');
    final localidades =
        await client.from('localidades').select('id, nome, tipo, latitude, longitude').eq('ativo', true).order('nome');
    final servicos = await client.from('servicos').select('nome, categoria_id').eq('ativo', true).order('ordem').order('nome');

    final listaCategorias = <Categoria>[
      for (final c in categorias)
        Categoria(
          id: c['id'] as int,
          slug: c['slug'] as String,
          nome: c['nome'] as String,
          icone: c['icone'] as String? ?? 'wrench',
        ),
    ];
    return _referencias = Referencias(
      categorias: listaCategorias,
      localidades: <Localidade>[
        for (final l in localidades)
          Localidade(
            id: l['id'] as int,
            nome: l['nome'] as String,
            tipo: l['tipo'] as String? ?? 'BAIRRO',
            ponto: l['latitude'] == null ? null : Ponto((l['latitude'] as num).toDouble(), (l['longitude'] as num).toDouble()),
          ),
      ],
      servicosPorArea: <String, List<String>>{
        for (final c in listaCategorias)
          c.nome: <String>[
            for (final s in servicos)
              if (s['categoria_id'] == c.id) s['nome'] as String,
          ],
      },
    );
  }

  // ----------------------------------------------------------------- Catálogo
  Pro _pro(Map<String, dynamic> linha) {
    final servicos = _textos(linha['servicos']);
    final destaque = linha['destaque'] as String?;
    return Pro(
      id: linha['id'] as String,
      name: linha['nome_exibicao'] as String,
      full: '', // o nome completo nunca sai do banco
      job: linha['profissao'] as String,
      area: linha['categoria_nome'] as String,
      district: linha['bairro'] as String? ?? 'Acopiara',
      distance: (linha['distancia_km'] as num?)?.toDouble(),
      verified: linha['verificado'] as bool? ?? false,
      mei: linha['mei'] as bool? ?? false,
      services: servicos,
      terms: <String>[...servicos, destaque ?? ''].join(' '),
      headline: destaque,
      photoUrl: urlDaFoto(linha['avatar_path'] as String?),
    );
  }

  Future<List<Pro>> buscarPrestadores({double? lat, double? lng}) async {
    final linhas = await client.rpc<List<dynamic>>('buscar_prestadores', params: <String, dynamic>{
      'p_lat': lat,
      'p_lng': lng,
      'p_limite': 100,
    });
    return <Pro>[for (final l in linhas) _pro(l as Map<String, dynamic>)];
  }

  /// Completa o perfil com o que a lista não traz. Nulo se saiu do ar.
  Future<Pro?> detalhar(Pro base, {double? lat, double? lng}) async {
    // Os documentos vêm em paralelo e, se falharem, o perfil abre sem eles.
    final documentos = documentosAprovados(base.id).catchError((Object _) => const <DocumentoPro>[]);
    final linhas = await client.rpc<List<dynamic>>('obter_prestador', params: <String, dynamic>{
      'p_id': base.id,
      'p_lat': lat,
      'p_lng': lng,
    });
    if (linhas.isEmpty) return null;
    final l = linhas.first as Map<String, dynamic>;
    return base.comDetalhes(
      about: l['sobre'] as String? ?? '',
      whatsapp: l['whatsapp'] as String? ?? '',
      qualifications: _textos(l['qualificacoes']),
      serves: _textos(l['atende']),
      neighborhoods: _textos(l['bairros_atendidos']),
      documentos: await documentos,
    );
  }

  // ------------------------------------------------- Portfólio e certificados
  /// Endereços temporários (1 hora) dos arquivos do bucket privado "documentos".
  Future<Map<String, String>> _urlsDosDocumentos(List<String> caminhos) async {
    if (caminhos.isEmpty) return <String, String>{};
    final resultados = await client.storage.from('documentos').createSignedUrlsResult(caminhos, 3600);
    return <String, String>{
      for (final r in resultados)
        if (r is SignedUrlSuccess) r.path: r.signedUrl,
    };
  }

  /// O que o cliente vê no perfil: só itens aprovados de perfis aprovados.
  Future<List<DocumentoPro>> documentosAprovados(String prestadorId) async {
    final linhas = await client.rpc<List<dynamic>>('documentos_do_prestador', params: <String, dynamic>{
      'p_id': prestadorId,
    });
    final itens = linhas.cast<Map<String, dynamic>>();
    final urls = await _urlsDosDocumentos(<String>[for (final i in itens) i['arquivo_path'] as String]);
    return <DocumentoPro>[
      for (final i in itens)
        if (urls[i['arquivo_path']] != null)
          DocumentoPro(
            id: i['id'] as String,
            tipo: TipoDocumento.de(i['tipo'] as String?),
            titulo: i['titulo'] as String,
            descricao: i['descricao'] as String?,
            url: urls[i['arquivo_path']]!,
          ),
    ];
  }

  // Guardado junto com a conta, para não valer para quem entrar depois.
  ({String uid, String id})? _meuPrestador;

  Future<String> _prestadorDeQuemEstaLogado() async {
    final uid = userId;
    if (uid == null) throw const BackendException('Entre na sua conta de novo.');
    final guardado = _meuPrestador;
    if (guardado != null && guardado.uid == uid) return guardado.id;
    final linha = await client.from('prestadores').select('id').eq('user_id', uid).maybeSingle();
    if (linha == null) throw const BackendException('Complete o seu perfil antes de enviar documentos.');
    final id = linha['id'] as String;
    _meuPrestador = (uid: uid, id: id);
    return id;
  }

  /// Todos os itens do próprio prestador, em qualquer situação.
  Future<List<MeuDocumento>> meusDocumentos() async {
    final prestador = await _prestadorDeQuemEstaLogado();
    final linhas = await client
        .from('documentos_prestador')
        .select('id, tipo, titulo, descricao, arquivo_path, status, motivo_rejeicao')
        .eq('prestador_id', prestador)
        .order('criado_em');
    final urls = await _urlsDosDocumentos(<String>[for (final l in linhas) l['arquivo_path'] as String]);
    return <MeuDocumento>[
      for (final l in linhas)
        MeuDocumento(
          id: l['id'] as String,
          tipo: TipoDocumento.de(l['tipo'] as String?),
          titulo: l['titulo'] as String,
          descricao: l['descricao'] as String?,
          caminho: l['arquivo_path'] as String,
          situacao: SituacaoDocumento.de(l['status'] as String?),
          motivo: l['motivo_rejeicao'] as String?,
          url: urls[l['arquivo_path']],
        ),
    ];
  }

  /// Envia a imagem e cria o item (sempre "em análise"). Se o banco recusar
  /// (por exemplo, já são 5 itens), o arquivo enviado é apagado.
  Future<void> enviarDocumento({
    required Uint8List bytes,
    required String extensao,
    required TipoDocumento tipo,
    required String titulo,
    String? descricao,
  }) async {
    final uid = userId;
    if (uid == null) throw const BackendException('Entre na sua conta de novo.');
    if (bytes.length > kMaxBytesDocumento) {
      throw const BackendException('A imagem passou de 3 MB. Escolha uma menor.');
    }
    final prestador = await _prestadorDeQuemEstaLogado();
    final ext = extensaoDeImagem('.$extensao');
    final caminho = '$uid/doc_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await client.storage.from('documentos').uploadBinary(
          caminho,
          bytes,
          fileOptions: FileOptions(contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext'),
        );
    try {
      await client.from('documentos_prestador').insert(<String, dynamic>{
        'prestador_id': prestador,
        'tipo': tipo.valor,
        'titulo': titulo.trim(),
        'descricao': (descricao ?? '').trim().isEmpty ? null : descricao!.trim(),
        'arquivo_path': caminho,
      });
    } catch (_) {
      try {
        await client.storage.from('documentos').remove(<String>[caminho]);
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> apagarDocumento(MeuDocumento documento) async {
    await client.from('documentos_prestador').delete().eq('id', documento.id);
    try {
      await client.storage.from('documentos').remove(<String>[documento.caminho]);
    } catch (_) {
      // O item já saiu do perfil; o arquivo solto é só espaço perdido.
    }
  }

  Future<Map<String, Ponto>> pontosDoMapa() async {
    final linhas = await client.rpc<List<dynamic>>('buscar_prestadores_no_mapa');
    return <String, Ponto>{
      for (final l in linhas.cast<Map<String, dynamic>>())
        l['id'] as String: Ponto((l['latitude'] as num).toDouble(), (l['longitude'] as num).toDouble()),
    };
  }

  // -------------------------------------------------------------------- Conta
  String _email(String documento) => '$documento@$loginDomain';

  Future<void> criarConta({
    required String nome,
    required String documento,
    required String senha,
    required String endereco,
  }) async {
    final resposta = await client.auth.signUp(
      email: _email(documento),
      password: senha,
      data: <String, dynamic>{'nome': nome, 'endereco': endereco},
    );
    if (resposta.session == null) {
      throw const BackendException(
        'A conta foi criada, mas o servidor pede confirmação por e-mail. Desligue "Confirm email" no Supabase.',
      );
    }
  }

  Future<void> entrar(String documento, String senha) async {
    await client.auth.signInWithPassword(email: _email(documento), password: senha);
  }

  Future<void> sair() => client.auth.signOut();

  // ------------------------------------------------------------------- Perfil
  Future<ProviderProfile?> meuPerfil() async {
    final uid = userId;
    if (uid == null) return null;
    final l = await client.from('prestadores').select('*, categorias(nome), localidades(nome)').eq('user_id', uid).maybeSingle();
    if (l == null) return null;
    final whatsapp = l['whatsapp'] as String? ?? '';
    return ProviderProfile(
      nomeCompleto: l['nome_completo'] as String,
      area: (l['categorias'] as Map<String, dynamic>?)?['nome'] as String? ?? '',
      endereco: l['endereco'] as String? ?? '',
      bairroBase: (l['localidades'] as Map<String, dynamic>?)?['nome'] as String? ?? '',
      sobre: l['sobre'] as String? ?? '',
      avatarPath: l['avatar_path'] as String?,
      consentimentoLgpd: true,
      situacao: l['status'] as String,
      whatsapp: whatsapp.startsWith('55') ? whatsapp.substring(2) : whatsapp,
      profissao: l['profissao'] as String? ?? '',
      servicos: _textos(l['servicos']),
      atende: _textos(l['atende']),
      bairrosAtendidos: _textos(l['bairros_atendidos']),
      mostrarNoMapa: l['mostrar_no_mapa'] as bool? ?? false,
      latitude: (l['latitude'] as num?)?.toDouble(),
      longitude: (l['longitude'] as num?)?.toDouble(),
      motivoRejeicao: l['motivo_rejeicao'] as String?,
      createdAt: l['criado_em'] as String,
      updatedAt: l['atualizado_em'] as String,
    );
  }

  Future<Map<String, dynamic>> _campos(ProviderProfile p) async {
    final refs = await carregarReferencias();
    final categoria = refs.categorias.where((c) => c.nome == p.area).firstOrNull;
    if (categoria == null) throw const BackendException('Selecione uma área de atuação.');
    final localidade = refs.localidades.where((l) => l.nome == p.bairroBase).firstOrNull;
    // A posição do prestador só é guardada se ele quiser aparecer no mapa com ela.
    final comPosicao = p.mostrarNoMapa && p.latitude != null && p.longitude != null;
    return <String, dynamic>{
      'nome_completo': p.nomeCompleto,
      'categoria_id': categoria.id,
      'profissao': p.profissao,
      'whatsapp': '55${p.whatsapp}',
      'endereco': p.endereco,
      'localidade_id': localidade?.id,
      'sobre': p.sobre,
      'servicos': p.servicos,
      // O banco só aceita estas três opções em "atende".
      'atende': <String>[
        for (final o in kOpcoesAtende)
          if (p.atende.contains(o)) o,
      ],
      'bairros_atendidos': p.bairrosAtendidos.take(kMaxBairrosAtendidos).toList(),
      'avatar_path': p.avatarPath,
      'mostrar_no_mapa': p.mostrarNoMapa,
      'latitude': comPosicao ? p.latitude : null,
      'longitude': comPosicao ? p.longitude : null,
    };
  }

  /// Primeiro cadastro: registra o aceite do termo vigente e entra na fila.
  Future<void> criarPerfil(ProviderProfile p) async {
    final uid = userId;
    final doc = documento;
    if (uid == null || doc == null) throw const BackendException('Entre na sua conta de novo.');
    final versao = await versaoDoTermo();
    await client.from('prestadores').insert(<String, dynamic>{
      ...await _campos(p),
      'user_id': uid,
      'cpf_cnpj': doc,
      'aceite_lgpd_versao': versao,
    });
  }

  Future<void> atualizarPerfil(ProviderProfile p) async {
    final uid = userId;
    if (uid == null) throw const BackendException('Entre na sua conta de novo.');
    await client.from('prestadores').update(await _campos(p)).eq('user_id', uid);
    final foto = p.avatarPath;
    if (foto == null || foto.isEmpty) return;
    try {
      await _apagarFotos(uid, manter: foto); // as fotos anteriores
    } catch (_) {
      // O perfil já foi salvo; a limpeza é tentada de novo na próxima vez.
    }
  }

  /// Apaga os arquivos da pasta do prestador, menos [manter].
  Future<void> _apagarFotos(String uid, {String? manter, String bucket = 'avatares'}) async {
    final arquivos = await client.storage.from(bucket).list(path: uid);
    final apagar = <String>[
      for (final arquivo in arquivos)
        if ('$uid/${arquivo.name}' != manter) '$uid/${arquivo.name}',
    ];
    if (apagar.isNotEmpty) await client.storage.from(bucket).remove(apagar);
  }

  Future<void> _mudarStatus(String status) async {
    final uid = userId;
    if (uid == null) throw const BackendException('Entre na sua conta de novo.');
    await client.from('prestadores').update(<String, dynamic>{'status': status}).eq('user_id', uid);
  }

  Future<void> pausarPerfil() => _mudarStatus('INATIVO');
  Future<void> reativarPerfil() => _mudarStatus('PENDENTE');

  Future<void> excluirPerfil() async {
    final uid = userId;
    if (uid == null) throw const BackendException('Entre na sua conta de novo.');
    // As fotos primeiro: se falhar, o perfil continua lá e dá para tentar de novo.
    await _apagarFotos(uid);
    await _apagarFotos(uid, bucket: 'documentos');
    await client.from('prestadores').delete().eq('user_id', uid);
  }

  Future<String> enviarFoto(Uint8List bytes, String extensao) async {
    final uid = userId;
    if (uid == null) throw const BackendException('Entre na sua conta de novo.');
    final ext = extensao == 'png' || extensao == 'webp' ? extensao : 'jpg';
    final caminho = '$uid/foto_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await client.storage.from('avatares').uploadBinary(
          caminho,
          bytes,
          fileOptions: FileOptions(contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext'),
        );
    return caminho;
  }

  // ------------------------------------------------------ LGPD, uso e suporte
  Future<String> versaoDoTermo() async => await client.rpc<String>('versao_termo_vigente');

  Future<String> textoDoTermo() async {
    final versao = await versaoDoTermo();
    final l = await client.from('termos_lgpd').select('texto').eq('versao', versao).single();
    return l['texto'] as String;
  }

  Future<void> registrarEvento(
    String tipo, {
    required String dispositivo,
    required String plataforma,
    String? categoria,
    String? prestador,
    String? termo,
  }) async {
    final slug =
        categoria == null ? null : (await carregarReferencias()).categorias.where((c) => c.nome == categoria).firstOrNull?.slug;
    await client.rpc<void>('registrar_evento', params: <String, dynamic>{
      'p_tipo': tipo,
      'p_dispositivo': dispositivo,
      'p_plataforma': plataforma,
      'p_categoria': slug,
      'p_prestador': prestador,
      'p_termo': termo,
    });
  }

  Future<int> abrirChamado({
    required String categoria,
    required String assunto,
    required String mensagem,
    required String dispositivo,
    String? nome,
    String? contato,
    String? prestadorDenunciado,
  }) async {
    final id = await client.rpc<dynamic>('abrir_chamado', params: <String, dynamic>{
      'p_categoria': categoria,
      'p_assunto': assunto,
      'p_mensagem': mensagem,
      'p_nome': nome,
      'p_contato': contato,
      'p_dispositivo': dispositivo,
      'p_prestador_denunciado': prestadorDenunciado,
    });
    return (id as num).toInt();
  }
}
