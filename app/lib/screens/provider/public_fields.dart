import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/account_store.dart';
import '../../data/catalog_data.dart';
import '../../data/text_utils.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import 'onde_atende.dart';

/// Dados que o cliente vê: WhatsApp, profissão, bairro, serviços e mapa.
/// Usado no cadastro ("Complete seu perfil") e na edição ("Meu perfil").
class CamposPublicosController {
  CamposPublicosController([ProviderProfile? perfil]) {
    if (perfil == null) return;
    whatsapp.text = formatWhatsapp(perfil.whatsapp);
    profissao.text = perfil.profissao;
    bairro = perfil.bairroBase;
    servicos = perfil.servicos.toSet();
    atende = perfil.atende.toSet();
    bairrosAtendidos = perfil.bairrosAtendidos.toList();
    mostrarNoMapa = perfil.mostrarNoMapa;
    latitude = perfil.latitude;
    longitude = perfil.longitude;
  }

  final TextEditingController whatsapp = TextEditingController();
  final TextEditingController profissao = TextEditingController();
  final FocusNode whatsappFocus = FocusNode();
  final FocusNode profissaoFocus = FocusNode();

  String bairro = '';
  Set<String> servicos = <String>{};

  /// "Casas", "Comércios" e/ou "Zona rural".
  Set<String> atende = <String>{};

  /// Em ordem de escolha, para a lista não pular de lugar.
  List<String> bairrosAtendidos = <String>[];
  bool mostrarNoMapa = false;
  double? latitude;
  double? longitude;

  bool get digitando => whatsappFocus.hasFocus || profissaoFocus.hasFocus;

  String get whatsappDigitos {
    final d = onlyDigits(whatsapp.text);
    return d.length > 11 && d.startsWith('55') ? d.substring(2) : d;
  }

  /// Serviços marcados que pertencem à área escolhida.
  List<String> servicosDa(String area) {
    final opcoes = kServicosPorArea[area] ?? const <String>[];
    // Serviço que saiu do catálogo continua no perfil até ser desmarcado.
    return <String>[
      ...opcoes.where(servicos.contains),
      ...servicos.where((s) => !kServicosPorArea.values.any((l) => l.contains(s))),
    ];
  }

  Map<String, String> erros(String area) {
    final e = <String, String>{};
    if (!whatsappValido(whatsappDigitos)) e['whatsapp'] = 'Informe o WhatsApp com DDD.';
    final p = profissao.text.trim();
    if (p.length < 2 || p.length > 60) e['profissao'] = 'Informe sua profissão.';
    if (!kBairros.contains(bairro)) e['bairro'] = 'Escolha seu bairro.';
    if ((kServicosPorArea[area] ?? const <String>[]).isNotEmpty && servicosDa(area).isEmpty) {
      e['servicos'] = 'Marque pelo menos um serviço.';
    }
    if (mostrarNoMapa && latitude == null) e['mapa'] = 'Capture sua posição ou desligue esta opção.';
    return e;
  }

  /// Erros da parte "onde você atende". [exigirAtende] vale para o cadastro novo.
  Map<String, String> errosOndeAtende({bool exigirAtende = false}) {
    final e = <String, String>{};
    if (exigirAtende && atende.isEmpty) e['atende'] = 'Marque pelo menos um lugar onde você atende.';
    return e;
  }

  void aplicar(ProviderProfile perfil) {
    perfil
      ..atende = <String>[
        for (final o in kOpcoesAtende)
          if (atende.contains(o)) o,
      ]
      ..bairrosAtendidos = bairrosAtendidos.take(kMaxBairrosAtendidos).toList()
      ..whatsapp = whatsappDigitos
      ..profissao = profissao.text.trim()
      ..bairroBase = bairro
      ..servicos = servicosDa(perfil.area)
      ..mostrarNoMapa = mostrarNoMapa
      ..latitude = mostrarNoMapa ? latitude : null
      ..longitude = mostrarNoMapa ? longitude : null;
  }

  void dispose() {
    whatsapp.dispose();
    profissao.dispose();
    whatsappFocus.dispose();
    profissaoFocus.dispose();
  }
}

/// Partes do bloco de dados públicos (o cadastro mostra cada uma na sua etapa).
enum CampoPublico { whatsapp, profissao, bairro, servicos, mapa }

class CamposPublicos extends StatefulWidget {
  const CamposPublicos({
    super.key,
    required this.controller,
    required this.area,
    required this.mostrarErros,
    required this.onChanged,
    this.mostrar = const <CampoPublico>{...CampoPublico.values},
    this.titulo = 'Como os clientes encontram você',
    this.semCartao = false,
  });

  final CamposPublicosController controller;
  final String area;
  final bool mostrarErros;
  final VoidCallback onChanged;

  /// Quais campos aparecem (todos, por padrão).
  final Set<CampoPublico> mostrar;

  /// Título do cartão; nulo para não mostrar.
  final String? titulo;

  /// Sem moldura própria, para usar dentro de outro cartão.
  final bool semCartao;

  @override
  State<CamposPublicos> createState() => _CamposPublicosState();
}

class _CamposPublicosState extends State<CamposPublicos> {
  bool _buscando = false;
  String? _erroPosicao;

  CamposPublicosController get c => widget.controller;

  void _mudou(VoidCallback acao) {
    setState(acao);
    widget.onChanged();
  }

  Future<void> _capturar() async {
    setState(() {
      _buscando = true;
      _erroPosicao = null;
    });
    String? erro;
    try {
      var permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied) permissao = await Geolocator.requestPermission();
      if (permissao == LocationPermission.denied || permissao == LocationPermission.deniedForever) {
        erro = 'Permita o acesso à localização nas configurações.';
      } else {
        // No Android, se o GPS estiver desligado, o sistema pergunta se quer ligar.
        final posicao = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 45)),
        );
        c.latitude = posicao.latitude;
        c.longitude = posicao.longitude;
      }
    } on LocationServiceDisabledException {
      erro = 'Ligue a localização do celular e tente de novo.';
      if (!kIsWeb) await Geolocator.openLocationSettings();
    } catch (_) {
      erro = 'Não foi possível obter sua posição. Tente de novo.';
    }
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _erroPosicao = erro;
    });
    widget.onChanged();
  }

  Widget _rotulado(String rotulo, Widget campo, String? erro, {String? ajuda}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldLabel(rotulo),
        const SizedBox(height: 6),
        campo,
        if (ajuda != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(ajuda, style: ts(12, color: AppColors.muted, lineHeight: 16)),
        ],
        FieldErrorText(widget.mostrarErros ? erro : null),
      ],
    );
  }

  Widget _escolhas(Iterable<String> opcoes, bool Function(String) ativa, ValueChanged<String> onTap) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final o in opcoes) AppChip(active: ativa(o), onTap: () => onTap(o), children: <Widget>[Flexible(child: Text(o))]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final erros = c.erros(widget.area);
    final opcoes = kServicosPorArea[widget.area] ?? const <String>[];
    bool tem(CampoPublico campo) => widget.mostrar.contains(campo);
    final blocos = <Widget>[
      if (widget.titulo != null) Text(widget.titulo!, style: ts(16, weight: FontWeight.w700, lineHeight: 24)),
      if (tem(CampoPublico.whatsapp))
        _rotulado(
          'WhatsApp',
          ControlField(
            controller: c.whatsapp,
            focusNode: c.whatsappFocus,
            hint: '(88) 99999-9999',
            maxLength: 19,
            keyboardType: TextInputType.phone,
            inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.allow(RegExp(r'[0-9()+\- ]'))],
            invalid: widget.mostrarErros && erros['whatsapp'] != null,
            onChanged: (_) => _mudou(() {}),
          ),
          erros['whatsapp'],
          ajuda: 'É por ele que os clientes chamam você. Só aparece depois que o perfil for aprovado.',
        ),
      if (tem(CampoPublico.profissao))
        _rotulado(
          'Profissão',
          ControlField(
            controller: c.profissao,
            focusNode: c.profissaoFocus,
            hint: 'Ex.: Eletricista, Manicure, Pedreiro',
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            invalid: widget.mostrarErros && erros['profissao'] != null,
            onChanged: (_) => _mudou(() {}),
          ),
          erros['profissao'],
        ),
      if (tem(CampoPublico.bairro))
        _rotulado(
          'Seu bairro',
          SeletorLocalidades(
            opcoes: kBairros,
            selecionadas: <String>{c.bairro},
            onTap: (b) => _mudou(() => c.bairro = b),
          ),
          erros['bairro'],
          ajuda: 'Onde você mora ou trabalha. É a partir dele que calculamos a distância até o cliente.',
        ),
      if (tem(CampoPublico.servicos) && opcoes.isNotEmpty)
        _rotulado(
          'Serviços que você oferece',
          _escolhas(
            opcoes,
            c.servicos.contains,
            (s) => _mudou(() => c.servicos.contains(s) ? c.servicos.remove(s) : c.servicos.add(s)),
          ),
          erros['servicos'],
        ),
      if (tem(CampoPublico.mapa)) ..._blocoDoMapa(erros),
    ];
    final coluna = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < blocos.length; i++) ...<Widget>[
          if (i > 0) SizedBox(height: i == 1 && widget.titulo != null ? 12 : 16),
          blocos[i],
        ],
      ],
    );
    if (widget.semCartao) return coluna;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: coluna,
    );
  }

  /// "Aparecer no mapa" e a captura da posição.
  List<Widget> _blocoDoMapa(Map<String, String> erros) {
    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(child: Text('Aparecer no mapa com a minha posição', style: ts(14, lineHeight: 20))),
          const SizedBox(width: 8),
          ToggleSwitch(
            value: c.mostrarNoMapa,
            semanticsLabel: 'Aparecer no mapa com a minha posição',
            onChanged: (v) => _mudou(() => c.mostrarNoMapa = v),
          ),
        ],
      ),
      Text(
        c.mostrarNoMapa
            ? 'Capture quando estiver no seu local de atendimento. O mapa mostra um ponto aproximado, deslocado até 150 m.'
            : 'Desligado: o mapa mostra apenas a região do seu bairro.',
        style: ts(12, color: AppColors.muted, lineHeight: 18),
      ),
      if (c.mostrarNoMapa)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppButton(
              kind: ButtonKind.outline,
              minHeight: 48,
              onPressed: _buscando ? null : _capturar,
              children: <Widget>[
                Text(_buscando
                    ? 'Buscando…'
                    : (c.latitude == null ? 'Usar minha localização atual' : 'Posição capturada. Atualizar')),
              ],
            ),
            FieldErrorText(_erroPosicao ?? (widget.mostrarErros ? erros['mapa'] : null)),
          ],
        ),
    ];
  }
}

/// Mostra o texto do termo de consentimento que será aceito.
Future<void> mostrarTermo(BuildContext context) async {
  const resumo = 'Modo de demonstração: seus dados ficam salvos apenas neste aparelho.';
  final servidor = AccountStore.instance.backend;
  final texto = servidor == null ? Future<String>.value(resumo) : servidor.textoDoTermo();
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.white,
      title: Text('Termo de privacidade (LGPD)', style: ts(16, weight: FontWeight.w700)),
      content: SingleChildScrollView(
        child: FutureBuilder<String>(
          future: texto,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Text(traduzirErro(snapshot.error!), style: ts(13));
            return Text(snapshot.data ?? 'Carregando…', style: ts(13, lineHeight: 20));
          },
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Fechar')),
      ],
    ),
  );
}
