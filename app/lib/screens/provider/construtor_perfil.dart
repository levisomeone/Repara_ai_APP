import '../../widgets/tema_escuro.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/account_store.dart';
import '../../data/catalog_data.dart';
import '../../data/documentos.dart';
import '../../data/text_utils.dart';
import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sheets.dart';
import '../termo_conta.dart';
import 'documentos_section.dart';
import 'onde_atende.dart';
import 'provider_profile_gate.dart';
import 'public_fields.dart';

const int _minSobre = 80;
const int _maxSobre = 800;
const int _maxFoto = 2 * 1024 * 1024;

enum _Etapa {
  voce('Foto e dados'),
  trabalho('Seu trabalho'),
  local('Localização e atendimento'),
  itens('Certificados e portfólio'),
  acesso('Acesso e envio');

  const _Etapa(this.titulo);
  final String titulo;
}

/// "Ser prestador": monta o perfil profissional em etapas (foto com recorte, dados,
/// trabalho, onde atende, certificados) e cria o acesso (CPF/CNPJ e senha) no fim.
/// Quem já tem conta e ainda não tem perfil começa direto, sem a parte da conta.
class ConstrutorPerfilScreen extends StatefulWidget {
  const ConstrutorPerfilScreen({super.key, required this.onConcluido});

  /// Chamado quando a pessoa fecha a tela de "perfil enviado".
  final VoidCallback onConcluido;

  @override
  State<ConstrutorPerfilScreen> createState() => _ConstrutorPerfilScreenState();
}

class _ConstrutorPerfilScreenState extends State<ConstrutorPerfilScreen> {
  final AccountStore _store = AccountStore.instance;

  // Quem já tem conta (criada na tela de acesso) começa com o que informou lá.
  late final TextEditingController _nome = TextEditingController(text: _doDaConta((d) => _store.accountName(d)));
  late final TextEditingController _endereco = TextEditingController(text: _doDaConta((d) => _store.accountData(d, 'endereco')));
  final TextEditingController _sobre = TextEditingController();
  final TextEditingController _documento = TextEditingController();
  final TextEditingController _senha = TextEditingController();
  final FocusNode _nomeFoco = FocusNode();
  final FocusNode _enderecoFoco = FocusNode();
  final FocusNode _sobreFoco = FocusNode();
  final FocusNode _documentoFoco = FocusNode();
  final FocusNode _senhaFoco = FocusNode();
  final ScrollController _rolagem = ScrollController();
  final CamposPublicosController _publicos = CamposPublicosController();
  late final TapGestureRecognizer _termoToque = TapGestureRecognizer()..onTap = () => mostrarTermoConta(context);

  late final List<_Etapa> _etapas = <_Etapa>[
    _Etapa.voce,
    _Etapa.trabalho,
    _Etapa.local,
    if (_store.remoto) _Etapa.itens,
    _Etapa.acesso,
  ];
  int _indice = 0;

  String _area = '';
  PickedPhoto? _foto;
  final List<NovoItemDocumento> _itens = <NovoItemDocumento>[];
  bool _lgpd = false;
  bool _verSenha = false;

  /// Etapas em que a pessoa já tentou avançar: só aí os erros aparecem.
  final Set<_Etapa> _tentou = <_Etapa>{};
  String? _mensagem;
  bool _enviando = false;
  bool _concluido = false;
  List<String> _falhas = <String>[];

  // Se o envio falhar no meio, o que já foi feito não se repete.
  PickedPhoto? _fotoEnviada;
  String? _caminhoDaFoto;

  String _doDaConta(String? Function(String documento) ler) {
    final documento = _store.currentDocumento;
    return documento == null ? '' : (ler(documento) ?? '');
  }

  _Etapa get _etapa => _etapas[_indice];
  bool get _logado => _store.currentDocumento != null;
  bool get _ultima => _indice == _etapas.length - 1;

  @override
  void initState() {
    super.initState();
    for (final f in <FocusNode>[_nomeFoco, _enderecoFoco, _sobreFoco, _documentoFoco, _senhaFoco]) {
      f.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _termoToque.dispose();
    for (final c in <TextEditingController>[_nome, _endereco, _sobre, _documento, _senha]) {
      c.dispose();
    }
    for (final f in <FocusNode>[_nomeFoco, _enderecoFoco, _sobreFoco, _documentoFoco, _senhaFoco]) {
      f.dispose();
    }
    _rolagem.dispose();
    _publicos.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------- Validação
  Map<String, String> _erros(_Etapa etapa) {
    final e = <String, String>{};
    final publicos = _publicos.erros(_area);
    switch (etapa) {
      case _Etapa.voce:
        final foto = _foto;
        if (foto == null) {
          e['foto'] = 'Escolha uma foto de perfil.';
        } else if (!foto.validType || foto.size > _maxFoto) {
          e['foto'] = 'Use uma imagem JPG, PNG ou WebP.';
        }
        if (_nome.text.trim().length < 3) e['nome'] = 'Informe seu nome completo.';
        for (final chave in const <String>['profissao', 'whatsapp']) {
          if (publicos[chave] != null) e[chave] = publicos[chave]!;
        }
      case _Etapa.trabalho:
        if (!kAreaNames.contains(_area)) e['area'] = 'Escolha sua área de atuação.';
        final sobre = _sobre.text.trim().length;
        if (sobre < _minSobre) e['sobre'] = 'Descreva seu trabalho em pelo menos $_minSobre caracteres.';
        if (sobre > _maxSobre) e['sobre'] = 'Use no máximo $_maxSobre caracteres.';
      case _Etapa.local:
        final endereco = _endereco.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (endereco.length < 8 || endereco.length > 220) e['endereco'] = 'Informe o endereço completo.';
        for (final chave in const <String>['bairro', 'mapa']) {
          if (publicos[chave] != null) e[chave] = publicos[chave]!;
        }
        e.addAll(_publicos.errosOndeAtende(exigirAtende: true));
      case _Etapa.itens:
        break;
      case _Etapa.acesso:
        if (!_logado) {
          if (!isValidCpfCnpj(onlyDigits(_documento.text))) e['documento'] = 'Informe um CPF ou CNPJ válido.';
          if (_senha.text.length < 8) e['senha'] = 'Crie uma senha com pelo menos 8 caracteres.';
        }
        if (!_lgpd) e['lgpd'] = 'Aceite os termos de privacidade para continuar.';
    }
    return e;
  }

  String? _erro(String chave) => _tentou.contains(_etapa) ? _erros(_etapa)[chave] : null;

  /// Os erros dos campos de [CamposPublicos] e [OndeAtendeCampos] aparecem sozinhos.
  bool get _mostrarErros => _tentou.contains(_etapa);

  // -------------------------------------------------------------- Navegação
  void _irPara(int indice) {
    setState(() {
      _indice = indice.clamp(0, _etapas.length - 1);
      _mensagem = null;
    });
    if (_rolagem.hasClients) _rolagem.jumpTo(0);
  }

  void _voltar() {
    FocusScope.of(context).unfocus();
    if (_indice > 0) {
      _irPara(_indice - 1);
    } else {
      voltarAoCatalogo(context);
    }
  }

  void _continuar() {
    FocusScope.of(context).unfocus();
    if (_enviando) return;
    setState(() {
      _tentou.add(_etapa);
      _mensagem = null;
    });
    if (_erros(_etapa).isNotEmpty) {
      _mostrarPrimeiroErro();
      return;
    }
    if (_ultima) {
      _enviar();
    } else {
      _irPara(_indice + 1);
    }
  }

  void _mostrarPrimeiroErro() {
    setState(() => _mensagem = 'Revise os campos destacados para continuar.');
    if (_rolagem.hasClients) {
      _rolagem.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  Future<void> _sair() async {
    final confirmar = await confirmExitDialog(context);
    if (!confirmar || !mounted) return;
    await _store.logout();
    if (mounted) irParaInicio(context);
  }

  // -------------------------------------------------------------------- Foto
  Future<void> _escolherFoto({bool reenquadrar = false}) async {
    FocusScope.of(context).unfocus();
    final foto = await escolherFotoRecortada(context, original: reenquadrar ? _foto?.original : null);
    if (!mounted || foto == null) return;
    setState(() => _foto = foto);
  }

  // ------------------------------------------------------------------ Itens
  Future<void> _novoItem({int? posicao}) async {
    FocusScope.of(context).unfocus();
    final atual = posicao == null ? null : _itens[posicao];
    final salvo = await showReparaSheet<bool>(
      context,
      (_) => NovoDocumentoSheet(
        inicial: atual,
        rotuloDoBotao: atual == null ? 'Adicionar ao perfil' : 'Salvar alterações',
        onSalvar: (item) async {
          if (posicao == null) {
            _itens.add(item);
          } else {
            _itens[posicao] = item;
          }
        },
      ),
    );
    if (salvo == true && mounted) setState(() {});
  }

  // ------------------------------------------------------------------ Envio
  Future<void> _enviar() async {
    setState(() {
      _enviando = true;
      _mensagem = null;
      _falhas = <String>[];
    });
    try {
      var documento = _store.currentDocumento;
      if (documento == null) {
        final digitos = onlyDigits(_documento.text);
        final conta = await _store.createAccount(
          nome: _nome.text.trim(),
          documento: digitos,
          senha: _senha.text,
          endereco: _enderecoLimpo,
        );
        if (!conta.ok) {
          _falhouEm(_Etapa.acesso, conta.error ?? 'Não foi possível criar a conta.');
          return;
        }
        documento = digitos;
      }

      final foto = _foto!;
      if (_fotoEnviada != foto) {
        _caminhoDaFoto = await savePhoto(foto);
        _fotoEnviada = foto;
      }

      final agora = DateTime.now().toIso8601String();
      final perfil = ProviderProfile(
        nomeCompleto: _nome.text.trim(),
        area: _area,
        endereco: _enderecoLimpo,
        sobre: _sobre.text.trim(),
        avatarPath: _caminhoDaFoto,
        consentimentoLgpd: true,
        createdAt: agora,
        updatedAt: agora,
      );
      _publicos.aplicar(perfil);
      await _store.saveProfile(documento, perfil);

      // O perfil já existe: o que falhar daqui para a frente não o desfaz.
      final falhas = <String>[];
      final servidor = _store.backend;
      if (servidor != null) {
        for (final item in _itens) {
          try {
            await servidor.enviarDocumento(
              bytes: item.bytes,
              extensao: item.extensao,
              tipo: item.tipo,
              titulo: item.titulo,
              descricao: item.descricao,
            );
          } catch (_) {
            falhas.add(item.titulo);
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _concluido = true;
        _enviando = false;
        _falhas = falhas;
      });
    } catch (erro) {
      if (!mounted) return;
      final texto = traduzirErro(erro);
      // Leva a pessoa para a etapa onde está o problema.
      final etapa = texto.contains('WhatsApp') ? _Etapa.voce : (texto.contains('CPF') ? _Etapa.acesso : _etapa);
      _falhouEm(etapa, texto);
    }
  }

  void _falhouEm(_Etapa etapa, String texto) {
    final indice = _etapas.indexOf(etapa);
    setState(() {
      _enviando = false;
      _indice = indice < 0 ? _indice : indice;
      _mensagem = texto;
    });
    if (_rolagem.hasClients) _rolagem.jumpTo(0);
  }

  String get _enderecoLimpo => _endereco.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  // ------------------------------------------------------------------ Peças
  Widget _cartao(List<Widget> filhos, {String? titulo}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (titulo != null) ...<Widget>[
            Text(titulo, style: ts(16, weight: FontWeight.w700, lineHeight: 24)),
            const SizedBox(height: 12),
          ],
          ...withGap(filhos, 16, axis: Axis.vertical),
        ],
      ),
    );
  }

  Widget _campo(String rotulo, Widget controle, {String? erro, String? ajuda, String? sufixo}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldLabel(rotulo, suffix: sufixo),
        const SizedBox(height: 6),
        controle,
        if (ajuda != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(ajuda, style: ts(12, color: AppColors.muted, lineHeight: 16)),
        ],
        FieldErrorText(erro),
      ],
    );
  }

  Widget _titulo(String titulo, String subtitulo, {Widget? extra}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(titulo, style: ts(24, weight: FontWeight.w700, lineHeight: 31, letterSpacing: -0.5)),
        const SizedBox(height: 6),
        Text(subtitulo, style: ts(14, color: AppColors.secondary, lineHeight: 21)),
        if (extra != null) extra,
      ],
    );
  }

  // ------------------------------------------------------------------ Etapas
  List<Widget> _conteudo() {
    switch (_etapa) {
      case _Etapa.voce:
        return _etapaVoce();
      case _Etapa.trabalho:
        return _etapaTrabalho();
      case _Etapa.local:
        return _etapaLocal();
      case _Etapa.itens:
        return _etapaItens();
      case _Etapa.acesso:
        return _etapaAcesso();
    }
  }

  List<Widget> _etapaVoce() {
    return <Widget>[
      _titulo(
        'Vamos montar o seu perfil',
        'Os clientes de Acopiara veem a sua foto, a profissão e os serviços. Leva uns minutos.',
        extra: _logado
            ? null
            : Align(
                alignment: Alignment.centerLeft,
                child: TextLink(
                  fontSize: 13,
                  minHeight: 36,
                  onTap: () => Navigator.of(context).pushReplacementNamed(AppRoutes.entrar),
                  children: const <Widget>[Text('Já tenho conta. Entrar')],
                ),
              ),
      ),
      _secaoFoto(),
      _cartao(titulo: 'Dados pessoais', <Widget>[
        _campo(
          'Nome completo',
          ControlField(
            controller: _nome,
            focusNode: _nomeFoco,
            maxLength: 120,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            invalid: _erro('nome') != null,
            onChanged: (_) => setState(() {}),
          ),
          erro: _erro('nome'),
          ajuda: 'É o nome que aparece no seu perfil no catálogo, depois da aprovação.',
        ),
        CamposPublicos(
          controller: _publicos,
          area: _area,
          mostrarErros: _mostrarErros,
          onChanged: () => setState(() {}),
          mostrar: const <CampoPublico>{CampoPublico.profissao, CampoPublico.whatsapp},
          titulo: null,
          semCartao: true,
        ),
      ]),
    ];
  }

  Widget _secaoFoto() {
    final foto = _foto;
    final nome = _nome.text.trim().isEmpty ? 'Prestador' : _nome.text.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: <Widget>[
          Pressable(
            onTap: () => _escolherFoto(),
            semanticsLabel: 'Escolher foto de perfil',
            child: SizedBox(
              width: 112,
              height: 112,
              child: Stack(
                children: <Widget>[
                  ProviderAvatar(initials: initialsOf(nome), preview: foto?.bytes, background: AppColors.white),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.brand,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.white, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: const AppIcon('camera', size: 16, color: AppColors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              AppButton(
                minHeight: 44,
                radius: 999,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                onPressed: () => _escolherFoto(),
                children: <Widget>[Text(foto == null ? 'Escolher foto' : 'Trocar foto')],
              ),
              if (foto?.original != null)
                AppButton(
                  kind: ButtonKind.secondary,
                  minHeight: 44,
                  radius: 999,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  onPressed: () => _escolherFoto(reenquadrar: true),
                  children: const <Widget>[Text('Ajustar o enquadramento')],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Use uma foto sua, de rosto, com boa luz. Na próxima tela você escolhe a parte certa da foto.',
            textAlign: TextAlign.center,
            style: ts(12, color: AppColors.secondary, lineHeight: 17),
          ),
          FieldErrorText(_erro('foto')),
        ],
      ),
    );
  }

  List<Widget> _etapaTrabalho() {
    final opcoes = kServicosPorArea[_area] ?? const <String>[];
    final sobre = _sobre.text.trim().length;
    // Vermelho só depois de tentar avançar (ou se passar do limite).
    final ruim = sobre > _maxSobre || (_tentou.contains(_Etapa.trabalho) && sobre < _minSobre);
    return <Widget>[
      _titulo('Sobre o seu trabalho', 'Conte o que você faz. É o que o cliente lê antes de chamar você.'),
      _cartao(<Widget>[
        _campo(
          'Área de atuação',
          AreaSelect(
            value: _area,
            invalid: _erro('area') != null,
            onChanged: (valor) => setState(() => _area = valor),
          ),
          erro: _erro('area'),
        ),
        _campo(
          'Descrição do trabalho',
          ControlField(
            controller: _sobre,
            focusNode: _sobreFoco,
            hint: 'Conte sua experiência, os serviços que faz e como você trabalha.',
            minLines: 6,
            maxLines: 6,
            maxLength: _maxSobre,
            minHeight: 140,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            invalid: _erro('sobre') != null,
            onChanged: (_) => setState(() {}),
          ),
          erro: _erro('sobre'),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: Text('Entre $_minSobre e $_maxSobre caracteres.', style: ts(12, color: AppColors.secondary, lineHeight: 16)),
            ),
            Text('${_sobre.text.length}/$_maxSobre',
                style: ts(12, weight: FontWeight.w500, color: ruim ? AppColors.error : AppColors.secondary, lineHeight: 16)),
          ],
        ),
      ]),
      if (_area.isNotEmpty && opcoes.isNotEmpty)
        CamposPublicos(
          controller: _publicos,
          area: _area,
          mostrarErros: _mostrarErros,
          onChanged: () => setState(() {}),
          mostrar: const <CampoPublico>{CampoPublico.servicos},
          titulo: null,
        ),
    ];
  }

  List<Widget> _etapaLocal() {
    return <Widget>[
      _titulo(
        'Localização e atendimento',
        'Diga onde você fica e quais lugares atende: bairros, distritos, sítios e zona rural.',
      ),
      _cartao(titulo: 'Sua localização', <Widget>[
        _campo(
          'Endereço',
          ControlField(
            controller: _endereco,
            focusNode: _enderecoFoco,
            hint: 'Rua, número, bairro e cidade',
            minLines: 2,
            maxLines: 2,
            maxLength: 220,
            minHeight: 72,
            keyboardType: TextInputType.streetAddress,
            inputFormatters: <TextInputFormatter>[noNewLines],
            invalid: _erro('endereco') != null,
            onChanged: (_) => setState(() {}),
          ),
          erro: _erro('endereco'),
          ajuda: 'O endereço não aparece no catálogo. Os clientes veem só o bairro.',
        ),
        CamposPublicos(
          controller: _publicos,
          area: _area,
          mostrarErros: _mostrarErros,
          onChanged: () => setState(() {}),
          mostrar: const <CampoPublico>{CampoPublico.bairro, CampoPublico.mapa},
          titulo: null,
          semCartao: true,
        ),
      ]),
      OndeAtendeCampos(
        controller: _publicos,
        mostrarErros: _mostrarErros,
        exigirAtende: true,
        onChanged: () => setState(() {}),
      ),
    ];
  }

  List<Widget> _etapaItens() {
    return <Widget>[
      _titulo(
        'Certificados e portfólio',
        'Mostre trabalhos que já fez e comprovantes de cursos e formação. É opcional e você pode adicionar depois.',
      ),
      _cartao(<Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text('Seus itens', style: ts(16, weight: FontWeight.w700, lineHeight: 24))),
            Text('${_itens.length} de $kMaxDocumentos', style: ts(13, weight: FontWeight.w600, color: AppColors.muted)),
          ],
        ),
        Text(
          'Até $kMaxDocumentos itens. A equipe analisa cada um antes de aparecer para os clientes, com o selo de '
          '"verificado". Evite imagens com CPF, endereço ou outros dados pessoais.',
          style: ts(13, color: AppColors.muted, lineHeight: 19),
        ),
        LayoutBuilder(
          builder: (context, caixa) {
            const espaco = 10.0;
            final lado = (caixa.maxWidth - espaco * 2) / 3;
            return Wrap(
              spacing: espaco,
              runSpacing: espaco,
              children: <Widget>[
                for (var i = 0; i < _itens.length; i++)
                  _MiniaturaNova(
                    item: _itens[i],
                    lado: lado,
                    onTap: () => _novoItem(posicao: i),
                    onRemover: () => setState(() => _itens.removeAt(i)),
                  ),
                if (_itens.length < kMaxDocumentos) _BotaoAdicionar(lado: lado, onTap: _novoItem),
              ],
            );
          },
        ),
        if (_itens.isEmpty)
          Text('Sem itens por enquanto? Tudo bem, é só tocar em Continuar.',
              style: ts(12, color: AppColors.muted, lineHeight: 16)),
      ]),
    ];
  }

  List<Widget> _etapaAcesso() {
    final foto = _foto;
    final bairro = _publicos.bairro;
    return <Widget>[
      _titulo(
        _logado ? 'Tudo certo para enviar' : 'Crie o seu acesso',
        _logado
            ? 'Revise e envie. A equipe analisa o perfil e ele aparece no catálogo quando for aprovado.'
            : 'Com o CPF ou CNPJ e a senha você volta aqui para editar o perfil. A equipe analisa antes de publicar.',
      ),
      _cartao(titulo: 'Resumo do perfil', <Widget>[
        Row(
          children: <Widget>[
            SizedBox(
              width: 56,
              height: 56,
              child: ClipOval(
                child: foto == null ? const ColoredBox(color: AppColors.soft) : Fotografia(child: Image.memory(foto.bytes, fit: BoxFit.cover)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(_nome.text.trim(), style: ts(15, weight: FontWeight.w600, lineHeight: 20)),
                  Text(
                    <String>[_publicos.profissao.text.trim(), _area].where((t) => t.isNotEmpty).join(' · '),
                    style: ts(13, color: AppColors.secondary, lineHeight: 18),
                  ),
                  if (bairro.isNotEmpty) Text(bairro, style: ts(13, color: AppColors.muted, lineHeight: 18)),
                ],
              ),
            ),
          ],
        ),
        Text(
          <String>[
            if (_publicos.atende.isNotEmpty) 'Atende: ${_publicos.atende.join(', ')}',
            '${_publicos.bairrosAtendidos.length} '
                '${_publicos.bairrosAtendidos.length == 1 ? 'localidade atendida' : 'localidades atendidas'}',
            if (_store.remoto) '${_itens.length} ${_itens.length == 1 ? 'item' : 'itens'} para análise',
          ].join('\n'),
          style: ts(13, color: AppColors.secondary, lineHeight: 20),
        ),
      ]),
      _cartao(titulo: _logado ? 'Sua conta' : 'Acesso ao app', <Widget>[
        if (_logado)
          _campo(
            'CPF ou CNPJ',
            Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: AppColors.subtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(formatCpfCnpj(_store.currentDocumento!), style: ts(16, color: AppColors.secondary, lineHeight: 24)),
            ),
          )
        else ...<Widget>[
          _campo(
            'CPF ou CNPJ',
            ControlField(
              controller: _documento,
              focusNode: _documentoFoco,
              hint: 'Somente números',
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[CpfCnpjFormatter()],
              invalid: _erro('documento') != null,
              onChanged: (_) => setState(() {}),
            ),
            erro: _erro('documento'),
            ajuda: 'Não aparece no catálogo. Serve só para entrar no app e para a análise do perfil.',
          ),
          _campo(
            'Senha',
            FieldShell(
              focusNode: _senhaFoco,
              invalid: _erro('senha') != null,
              padding: const EdgeInsets.only(left: 14, right: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _senha,
                      focusNode: _senhaFoco,
                      obscureText: !_verSenha,
                      keyboardType: TextInputType.visiblePassword,
                      onChanged: (_) => setState(() {}),
                      style: ts(16, lineHeight: 24),
                      cursorColor: AppColors.brand,
                      decoration: bareInput(hint: 'Pelo menos 8 caracteres'),
                    ),
                  ),
                  RoundIconButton(
                    size: 44,
                    semanticsLabel: _verSenha ? 'Ocultar senha' : 'Mostrar senha',
                    onTap: () => setState(() => _verSenha = !_verSenha),
                    icon: AppIcon(_verSenha ? 'eye-off' : 'eye-login', size: 20, strokeWidth: 2, color: AppColors.brand),
                  ),
                ],
              ),
            ),
            erro: _erro('senha'),
          ),
        ],
      ]),
      _cartao(<Widget>[
        Pressable(
          scale: 1,
          onTap: () => setState(() => _lgpd = !_lgpd),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CheckMark(checked: _lgpd, size: 24, invalid: _erro('lgpd') != null),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: ts(14, color: AppColors.secondary, lineHeight: 24),
                    children: <InlineSpan>[
                      const TextSpan(text: 'Li e aceito os '),
                      TextSpan(
                        text: 'termos de privacidade',
                        style: ts(14,
                            weight: FontWeight.w600,
                            color: AppColors.brand,
                            lineHeight: 24,
                            decoration: TextDecoration.underline),
                        recognizer: _termoToque,
                      ),
                      const TextSpan(text: ' e autorizo o tratamento de dados para criação do meu perfil'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        FieldErrorText(_erro('lgpd'), top: 0),
        if (_store.remoto)
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(
              fontSize: 13,
              minHeight: 32,
              onTap: () => mostrarTermo(context),
              children: const <Widget>[Text('Ler o termo de publicação do perfil (LGPD)')],
            ),
          ),
      ]),
    ];
  }

  // ---------------------------------------------------------------- Concluído
  Widget _telaConcluido() {
    return Scaffold(
      backgroundColor: AppColors.subtle,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(color: AppColors.okBg, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: const AppIcon('check', size: 36, color: AppColors.teal, strokeWidth: 2.4),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Perfil enviado!',
                      textAlign: TextAlign.center, style: ts(26, weight: FontWeight.w700, lineHeight: 33, letterSpacing: -0.6)),
                  const SizedBox(height: 10),
                  Text(
                    _store.remoto
                        ? 'A equipe do Repara aí! vai analisar o seu perfil. Quando for aprovado, ele aparece no '
                            'catálogo para os clientes. Você acompanha tudo em Meu perfil.'
                        : 'Modo de demonstração: o perfil ficou salvo só neste aparelho.',
                    textAlign: TextAlign.center,
                    style: ts(14, color: AppColors.secondary, lineHeight: 22),
                  ),
                  if (_falhas.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    MessageBanner(
                      text: 'Não foi possível enviar ${_falhas.length == 1 ? 'este item' : 'estes itens'}: '
                          '${_falhas.join(', ')}. Adicione de novo em Meu perfil.',
                      ok: false,
                    ),
                  ] else if (_itens.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    MessageBanner(
                      text: '${_itens.length} ${_itens.length == 1 ? 'item enviado' : 'itens enviados'} para análise.',
                      ok: true,
                    ),
                  ],
                  const SizedBox(height: 24),
                  AppButton(
                    expand: true,
                    minHeight: 52,
                    fontSize: 16,
                    onPressed: widget.onConcluido,
                    children: const <Widget>[Text('Ver meu perfil')],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------- Tela
  @override
  Widget build(BuildContext context) {
    if (_concluido) return _telaConcluido();
    final topo = MediaQuery.of(context).padding.top;
    final tecladoAberto = MediaQuery.of(context).viewInsets.bottom > 0;
    final progresso = (_indice + 1) / _etapas.length;
    return PopScope(
      canPop: _indice == 0 && !_enviando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_enviando) _voltar();
      },
      child: Scaffold(
        backgroundColor: AppColors.subtle,
        body: Column(
          children: <Widget>[
            Container(
              padding: EdgeInsets.only(top: topo, left: 8, right: 8),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                children: <Widget>[
                  SizedBox(
                    height: 56,
                    child: Row(
                      children: <Widget>[
                        RoundIconButton(
                          semanticsLabel: _indice == 0 ? 'Voltar ao catálogo' : 'Etapa anterior',
                          onTap: _enviando ? null : _voltar,
                          icon: const AppIcon('arrow', size: 22, color: AppColors.brand),
                        ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text('Ser prestador', style: ts(16, weight: FontWeight.w600, lineHeight: 20)),
                              Text('Etapa ${_indice + 1} de ${_etapas.length} · ${_etapa.titulo}',
                                  style: ts(12, color: AppColors.muted, lineHeight: 16)),
                            ],
                          ),
                        ),
                        if (_logado)
                          Pressable(
                            onTap: _enviando ? null : _sair,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              alignment: Alignment.center,
                              child: Text('Sair', style: ts(14, weight: FontWeight.w600, color: AppColors.brand)),
                            ),
                          )
                        else
                          const SizedBox(width: 48),
                      ],
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progresso,
                      minHeight: 3,
                      backgroundColor: AppColors.border,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.amber),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _rolagem,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Column(
                        key: ValueKey<_Etapa>(_etapa),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (_mensagem != null) ...<Widget>[
                            MessageBanner(text: _mensagem!, ok: false),
                            const SizedBox(height: 16),
                          ],
                          ...withGap(_conteudo(), 16, axis: Axis.vertical),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!tecladoAberto) _barraDeBaixo(),
          ],
        ),
      ),
    );
  }

  Widget _barraDeBaixo() {
    final fundo = MediaQuery.of(context).padding.bottom;
    final rotulo = _enviando ? 'Enviando perfil…' : (_ultima ? 'Enviar meu perfil' : 'Continuar');
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, fundo > 12 ? fundo : 12),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Row(
            children: <Widget>[
              if (_indice > 0) ...<Widget>[
                Expanded(
                  child: AppButton(
                    kind: ButtonKind.secondary,
                    minHeight: 52,
                    fontSize: 16,
                    padding: EdgeInsets.zero,
                    onPressed: _enviando ? null : _voltar,
                    children: const <Widget>[Text('Voltar')],
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: AppButton(
                  minHeight: 52,
                  fontSize: 16,
                  disabledBackground: AppColors.border,
                  disabledForeground: AppColors.muted,
                  onPressed: _enviando ? null : _continuar,
                  children: <Widget>[
                    if (_enviando) const Spinner(color: AppColors.muted),
                    Text(rotulo),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Item ainda não enviado: miniatura com o nome e um "x" para tirar.
class _MiniaturaNova extends StatelessWidget {
  const _MiniaturaNova({required this.item, required this.lado, required this.onTap, required this.onRemover});
  final NovoItemDocumento item;
  final double lado;
  final VoidCallback onTap;
  final VoidCallback onRemover;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: lado,
      height: lado,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Pressable(
              onTap: onTap,
              child: Semantics(
                button: true,
                label: '${item.tipo.rotulo}: ${item.titulo}. Tocar para editar',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      Fotografia(child: Image.memory(item.bytes,
                          fit: BoxFit.cover, cacheWidth: 360, errorBuilder: (c, e, s) => const ColoredBox(color: AppColors.soft))),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[Color(0x00000000), Color(0xB3000000)],
                            ),
                          ),
                          child: Text(item.titulo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(11, weight: FontWeight.w600, color: AppColors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 2,
            top: 2,
            child: Pressable(
              onTap: onRemover,
              semanticsLabel: 'Remover ${item.titulo}',
              child: Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(color: Color(0xCC0F1F2A), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: const AppIcon('x', size: 14, color: AppColors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoAdicionar extends StatelessWidget {
  const _BotaoAdicionar({required this.lado, required this.onTap});
  final double lado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: 'Adicionar certificado ou item do portfólio',
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            color: AppColors.subtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.45), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const AppIcon('camera', size: 24, color: AppColors.brand),
              const SizedBox(height: 6),
              Text('Adicionar', style: ts(12, weight: FontWeight.w600, color: AppColors.brand)),
            ],
          ),
        ),
      ),
    );
  }
}
