import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/catalog_data.dart';
import '../../data/models.dart';
import '../../data/ruas_demo.dart';
import '../../data/text_utils.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../../widgets/sheets.dart';

/// Acopiara fica dentro deste retângulo. Fora dele, o app pede para digitar o bairro.
bool foraDeAcopiara(double latitude, double longitude) =>
    latitude < -6.18 || latitude > -6.0 || longitude < -39.55 || longitude > -39.34;

enum EstadoGps { permissao, localizando, ativa, negada, bloqueada, desligada, semSinal, fora, pausada }

/// Painel "Onde você está?" (LocationPanel.tsx).
class LocationPanel extends StatefulWidget {
  const LocationPanel({
    super.key,
    required this.atual,
    required this.onAplicar,
    required this.onFechar,
    required this.onPausar,
  });

  final Localizacao? atual;

  /// Recebe a localização escolhida e, se for GPS ativo, o acompanhamento em tempo real.
  final void Function(Localizacao local, StreamSubscription<Position>? monitor) onAplicar;
  final VoidCallback onFechar;
  final VoidCallback onPausar;

  @override
  State<LocationPanel> createState() => _LocationPanelState();
}

class _LocationPanelState extends State<LocationPanel> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 300), reverseDuration: const Duration(milliseconds: 220))
    ..forward();

  String? _modo;
  EstadoGps _estado = EstadoGps.permissao;
  Localizacao? _detectado;
  String _selecionado = '';
  Rua? _rua;
  bool _foco = false;
  bool _fechando = false;

  final TextEditingController _busca = TextEditingController();
  final FocusNode _campo = FocusNode();

  StreamSubscription<Position>? _monitor;
  Timer? _temporizador;
  Timer? _limite;
  int _versao = 0;
  bool _transferido = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final atual = widget.atual;
    _modo = atual?.isMapa ?? false ? null : atual?.modo;
    if (atual != null && atual.isGps) {
      _estado = atual.ativa ? EstadoGps.ativa : EstadoGps.pausada;
      _detectado = atual;
    }
    if (atual != null && atual.modo == 'digitado') {
      _selecionado = atual.rotulo ?? atual.bairro;
      _rua = kRuasDemo.where((r) => atual.rotulo != null && atual.rotulo!.startsWith(r.nome)).firstOrNull;
    }
    _campo.addListener(() {
      if (_campo.hasFocus && !_foco && mounted) setState(() => _foco = true);
    });
  }

  /// Voltou das configurações do celular: tenta de novo sozinho.
  bool _abriuAjustes = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _abriuAjustes && mounted) {
      _abriuAjustes = false;
      _iniciarGps();
    }
  }

  Future<void> _abrirAjustes({required bool doApp}) async {
    _abriuAjustes = true;
    final abriu = doApp ? await Geolocator.openAppSettings() : await Geolocator.openLocationSettings();
    if (!abriu) _abriuAjustes = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_transferido) _pararNovoMonitor();
    _temporizador?.cancel();
    _limite?.cancel();
    _anim.dispose();
    _busca.dispose();
    _campo.dispose();
    super.dispose();
  }

  void _pararNovoMonitor() {
    _versao++;
    _monitor?.cancel();
    _monitor = null;
    _temporizador?.cancel();
    _limite?.cancel();
  }

  Future<void> _fechar() async {
    if (_fechando) return;
    _pararNovoMonitor();
    setState(() => _fechando = true);
    FocusScope.of(context).unfocus();
    await _anim.reverse();
    widget.onFechar();
  }

  void _escolherModo(String novo) {
    if (novo == _modo) return;
    setState(() {
      if (novo == 'digitado' && _monitor != null) {
        _pararNovoMonitor();
        _estado = EstadoGps.permissao;
        _detectado = null;
      }
      _modo = novo;
      _foco = false;
    });
  }

  Future<void> _iniciarGps() async {
    _pararNovoMonitor();
    setState(() {
      _modo = 'gps';
      _estado = EstadoGps.localizando;
      _detectado = null;
    });
    final requisicao = _versao;
    final inicio = DateTime.now();

    // Mostra o resultado depois de pelo menos 700 ms de "Encontrando você...".
    void exibir(VoidCallback acao) {
      _temporizador?.cancel();
      final passou = DateTime.now().difference(inicio).inMilliseconds;
      _temporizador = Timer(Duration(milliseconds: math.max(0, 700 - passou)), () {
        if (_versao == requisicao && mounted) acao();
      });
    }

    void falhar(EstadoGps estado) {
      exibir(() {
        _pararNovoMonitor();
        setState(() {
          _estado = estado;
          _detectado = null;
        });
      });
    }

    try {
      var permissao = await Geolocator.checkPermission();
      if (permissao == LocationPermission.denied) permissao = await Geolocator.requestPermission();
      if (_versao != requisicao) return;
      if (permissao == LocationPermission.denied) {
        falhar(EstadoGps.negada);
        return;
      }
      if (permissao == LocationPermission.deniedForever) {
        falhar(EstadoGps.bloqueada);
        return;
      }
      var ligado = await Geolocator.isLocationServiceEnabled();
      if (!ligado && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        // Pedir a posição com o GPS desligado faz o Android abrir a janela
        // "Ativar a localização?" por cima do app.
        try {
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(timeLimit: Duration(seconds: 45)),
          );
        } catch (_) {}
        ligado = await Geolocator.isLocationServiceEnabled();
      }
      if (_versao != requisicao) return;
      if (!ligado) {
        falhar(EstadoGps.desligada);
        return;
      }
      var recebeu = false;
      _limite = Timer(const Duration(seconds: 12), () {
        if (!recebeu && _versao == requisicao) falhar(EstadoGps.semSinal);
      });
      _monitor = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      ).listen(
        (posicao) {
          recebeu = true;
          _limite?.cancel();
          exibir(() {
            if (foraDeAcopiara(posicao.latitude, posicao.longitude)) {
              _pararNovoMonitor();
              setState(() {
                _estado = EstadoGps.fora;
                _detectado = null;
              });
              return;
            }
            // O mapa é ilustrativo: sem endereço exato, informamos só a cidade.
            setState(() {
              _estado = EstadoGps.ativa;
              _detectado = Localizacao(
                modo: 'gps',
                bairro: 'Acopiara',
                ativa: true,
                latitude: posicao.latitude,
                longitude: posicao.longitude,
              );
            });
          });
        },
        onError: (Object erro) {
          recebeu = true;
          falhar(erro is PermissionDeniedException ? EstadoGps.negada : EstadoGps.semSinal);
        },
      );
    } catch (erro) {
      if (_versao == requisicao) {
        falhar(erro is PermissionDeniedException ? EstadoGps.negada : EstadoGps.semSinal);
      }
    }
  }

  void _pausar() {
    _pararNovoMonitor();
    final atual = widget.atual;
    if (atual != null && atual.isGps && atual.ativa) widget.onPausar();
    setState(() {
      _estado = EstadoGps.pausada;
      _detectado = null;
    });
  }

  bool get _valido =>
      _modo == 'digitado' ? _selecionado.isNotEmpty : (_modo == 'gps' && _estado == EstadoGps.ativa && _detectado != null);

  Future<void> _aplicar() async {
    Localizacao? local;
    if (_modo == 'digitado' && _selecionado.isNotEmpty) {
      final rua = _rua;
      local = rua == null
          ? Localizacao(modo: 'digitado', bairro: _selecionado, ativa: false)
          : Localizacao(
              modo: 'digitado',
              bairro: rua.bairro,
              ativa: false,
              latitude: rua.ponto.latitude,
              longitude: rua.ponto.longitude,
              rotulo: '${rua.nome}, ${rua.bairro}',
            );
    } else if (_modo == 'gps' && _estado == EstadoGps.ativa) {
      local = _detectado;
    }
    if (local == null || _fechando) return;
    _transferido = local.isGps && _monitor != null;
    final monitor = _transferido ? _monitor : null;
    if (!_transferido) _pararNovoMonitor();
    _temporizador?.cancel();
    _limite?.cancel();
    setState(() => _fechando = true);
    FocusScope.of(context).unfocus();
    await _anim.reverse();
    widget.onAplicar(local, monitor);
    widget.onFechar();
  }

  /// Ruas primeiro (começando pelo que foi digitado), depois os bairros.
  List<_Sugestao> get _sugestoes {
    final busca = _busca.text.trim();
    if (busca.isEmpty) return const <_Sugestao>[];
    final alvo = normalize(busca);
    final ruas = kRuasDemo.where((r) => normalize('${r.nome} ${r.bairro}').contains(alvo)).toList()
      ..sort((a, b) {
        final pa = normalize(a.nome).contains(alvo) ? 0 : 1;
        final pb = normalize(b.nome).contains(alvo) ? 0 : 1;
        return pa != pb ? pa - pb : normalize(a.nome).compareTo(normalize(b.nome));
      });
    final bairros = kBairros.where((b) => normalize(b).contains(alvo));
    return <_Sugestao>[
      for (final r in ruas.take(5)) _Sugestao(r.nome, 'Rua · ${r.bairro}', rua: r),
      for (final b in bairros.take(2)) _Sugestao(b, 'Bairro · Acopiara'),
    ].take(6).toList();
  }

  void _escolherSugestao(_Sugestao s) {
    setState(() {
      _rua = s.rua;
      _selecionado = s.rua == null ? s.nome : '${s.nome}, ${s.rua!.bairro}';
      _busca.clear();
      _foco = false;
    });
    _campo.unfocus();
  }

  void _digitar() {
    _escolherModo('digitado');
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (mounted) _campo.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return SheetOverlay(
      animation: _anim,
      onDismiss: _fechar,
      child: SheetBody(
        title: 'Onde você está?',
        titleStyle: ts(22, weight: FontWeight.w600, lineHeight: 30, letterSpacing: -0.35),
        onClose: _fechar,
        handleArea: true,
        dragThreshold: 70,
        headingPadding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 5, 20, 20),
        closeButtonSize: 48,
        closeIconSize: 24,
        fixedHeight: _foco ? media.size.height * 0.88 : null,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Encontre uma mão amiga perto de você.', style: pStyle(size: 13, lineHeight: 21)),
            const SizedBox(height: 20),
            _opcao(
              modo: 'gps',
              icone: const AppIcon('gps', color: AppColors.brand),
              titulo: 'Usar minha localização atual',
              descricao: 'Pelo GPS do celular, em tempo real.',
              detalhes: _detalhesGps(),
            ),
            const SizedBox(height: 12),
            _opcao(
              modo: 'digitado',
              icone: const _PinBusca(),
              titulo: 'Digitar minha localização',
              descricao: 'Bairro, rua ou ponto de referência.',
              detalhes: _detalhesDigitado(),
            ),
          ],
        ),
        footer: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: <Widget>[
              TextLink(
                fontSize: 14,
                minHeight: 48,
                minWidth: 65,
                onTap: _fechar,
                children: const <Widget>[Text('Cancelar')],
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: AppButton(
                      expand: true,
                      fontSize: 16,
                      minHeight: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      disabledBackground: const Color(0xFFE2E8EC),
                      disabledForeground: const Color(0xFF657581),
                      onPressed: _valido && !_fechando ? _aplicar : null,
                      children: const <Widget>[Text('Aplicar')],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _opcao({
    required String modo,
    required Widget icone,
    required String titulo,
    required String descricao,
    required Widget detalhes,
  }) {
    final selecionada = _modo == modo;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: selecionada ? const Color(0x66E3F1F4) : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selecionada ? AppColors.brand : AppColors.border, width: selecionada ? 2 : 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Pressable(
            onTap: () => _escolherModo(modo),
            semanticsLabel: titulo,
            child: Container(
              constraints: const BoxConstraints(minHeight: 96),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: icone,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(titulo, style: ts(16, weight: FontWeight.w600, lineHeight: 22, letterSpacing: -0.25)),
                        const SizedBox(height: 4),
                        Text(descricao, style: ts(13, color: AppColors.secondary, lineHeight: 19)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selecionada ? AppColors.brand : AppColors.transparent,
                      border: Border.all(color: selecionada ? AppColors.brand : const Color(0xFFBDCCD4), width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: selecionada ? const AppIcon('check', size: 15, color: AppColors.white) : null,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: selecionada ? 1 : 0,
              child: selecionada
                  ? Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), child: detalhes)
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detalhesGps() {
    switch (_estado) {
      case EstadoGps.permissao:
      case EstadoGps.pausada:
        final pausada = _estado == EstadoGps.pausada;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              pausada
                  ? 'A localização em tempo real está pausada.'
                  : 'Vamos pedir permissão para acessar a localização do seu celular.',
              style: pStyle(size: 13, lineHeight: 21),
            ),
            const SizedBox(height: 14),
            AppButton(
              expand: true,
              fontSize: 15,
              onPressed: _iniciarGps,
              children: <Widget>[Text(pausada ? 'Retomar localização' : 'Permitir localização')],
            ),
          ],
        );
      case EstadoGps.localizando:
        return Container(
          constraints: const BoxConstraints(minHeight: 100),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const _PulsoGps(),
              const SizedBox(width: 18),
              Text('Encontrando você...', style: ts(14, color: AppColors.secondary)),
            ],
          ),
        );
      case EstadoGps.ativa:
        final detectado = _detectado;
        if (detectado == null) return const SizedBox.shrink();
        final lugar = detectado.bairro == 'Acopiara' ? 'Acopiara' : '${detectado.bairro}, Acopiara';
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const PontoAtivo(),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text('Localização em tempo real ativa', style: ts(14, weight: FontWeight.w600, lineHeight: 20)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text('Você está em: $lugar', style: pStyle(size: 13, lineHeight: 20)),
                    Text('Atualizado agora', style: ts(12, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              TextLink(
                minHeight: 48,
                minWidth: 48,
                underline: true,
                onTap: _pausar,
                children: const <Widget>[Text('Pausar')],
              ),
            ],
          ),
        );
      case EstadoGps.negada:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Permissão negada. Ative a localização nos ajustes do celular ou digite seu bairro.',
              style: ts(13, color: AppColors.error, lineHeight: 21),
            ),
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AppButton(
                  kind: ButtonKind.outline,
                  minHeight: 48,
                  fontSize: 13,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onPressed: _iniciarGps,
                  children: const <Widget>[Text('Tentar de novo')],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextLink(
                    fontSize: 13,
                    minHeight: 48,
                    onTap: _digitar,
                    children: const <Widget>[Text('Digitar localização')],
                  ),
                ),
              ],
            ),
          ],
        );
      case EstadoGps.desligada:
      case EstadoGps.bloqueada:
        final desligada = _estado == EstadoGps.desligada;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              desligada
                  ? 'A localização do celular está desligada. Ligue para ver quem está perto de você.'
                  : 'A permissão de localização está bloqueada. Libere nas configurações do app.',
              style: ts(13, color: AppColors.error, lineHeight: 21),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                // No navegador não dá para abrir as configurações por código.
                if (!kIsWeb)
                  AppButton(
                    minHeight: 48,
                    fontSize: 13,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    onPressed: () => _abrirAjustes(doApp: !desligada),
                    children: <Widget>[Text(desligada ? 'Ligar localização' : 'Abrir configurações')],
                  ),
                AppButton(
                  kind: ButtonKind.outline,
                  minHeight: 48,
                  fontSize: 13,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onPressed: _iniciarGps,
                  children: const <Widget>[Text('Tentar de novo')],
                ),
                TextLink(
                  fontSize: 13,
                  minHeight: 48,
                  onTap: _digitar,
                  children: const <Widget>[Text('Digitar localização')],
                ),
              ],
            ),
          ],
        );
      case EstadoGps.semSinal:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Não conseguimos encontrar você. Verifique se o GPS está ligado.',
                style: ts(13, color: AppColors.error, lineHeight: 21)),
            const SizedBox(height: 12),
            AppButton(
              kind: ButtonKind.outline,
              minHeight: 48,
              fontSize: 13,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              onPressed: _iniciarGps,
              children: const <Widget>[Text('Tentar de novo')],
            ),
          ],
        );
      case EstadoGps.fora:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Você parece estar fora de Acopiara. Digite um bairro para ver os profissionais da cidade.',
              style: pStyle(size: 13, lineHeight: 21),
            ),
            TextLink(
              fontSize: 13,
              minHeight: 48,
              onTap: _digitar,
              children: const <Widget>[Text('Digitar localização')],
            ),
          ],
        );
    }
  }

  Widget _detalhesDigitado() {
    if (_selecionado.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(999)),
            child: Row(
              children: <Widget>[
                RawSvgIcon(kPinAmberSvg, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('$_selecionado, Acopiara', style: ts(13, weight: FontWeight.w600, color: AppColors.brand)),
                ),
                RoundIconButton(
                  size: 48,
                  semanticsLabel: 'Limpar localização selecionada',
                  onTap: () {
                    setState(() {
                      _selecionado = '';
                      _rua = null;
                    });
                    Future<void>.delayed(Duration.zero, () {
                      if (mounted) _campo.requestFocus();
                    });
                  },
                  icon: const AppIcon('x', color: AppColors.brand),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _rua == null
                ? 'Vamos ordenar os profissionais pela distância daqui.'
                : 'Vamos mostrar no mapa quem está a até 300 m daqui.',
            style: pStyle(size: 13, lineHeight: 21),
          ),
        ],
      );
    }
    final sugestoes = _sugestoes;
    final busca = _busca.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldShell(
          focusNode: _campo,
          height: 52,
          radius: 14,
          focusBorderWidth: 2,
          ringWidth: 4,
          ringColor: AppColors.soft,
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: <Widget>[
              const AppIcon('search', size: 20, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _busca,
                  focusNode: _campo,
                  textInputAction: TextInputAction.search,
                  style: ts(13, color: AppColors.ink),
                  cursorColor: AppColors.brand,
                  decoration: bareInput(hint: 'Ex.: Rua Padre Cícero, Cohab', fontSize: 13),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (sugestoes.isNotEmpty) _escolherSugestao(sugestoes.first);
                  },
                ),
              ),
              if (busca.isNotEmpty)
                RoundIconButton(
                  size: 48,
                  semanticsLabel: 'Limpar busca de localização',
                  onTap: () {
                    setState(() => _busca.clear());
                    _campo.requestFocus();
                  },
                  icon: const AppIcon('x', color: AppColors.muted),
                ),
            ],
          ),
        ),
        if (sugestoes.isNotEmpty) const SizedBox(height: 8),
        for (final sugestao in sugestoes)
          Pressable(
            onTap: () => _escolherSugestao(sugestao),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(
                children: <Widget>[
                  const AppIcon('pin', size: 20, color: AppColors.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _Trecho(nome: sugestao.nome, busca: busca),
                        Text(sugestao.detalhe, style: ts(12, color: AppColors.muted, lineHeight: 18)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (busca.trim().isNotEmpty && sugestoes.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Não encontramos essa rua em Acopiara. Tente o nome do bairro ou um destes:',
                    style: pStyle(size: 13, lineHeight: 21)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final rua in kRuasDemo.take(3))
                      AppChip(
                        minHeight: 48,
                        onTap: () => _escolherSugestao(_Sugestao(rua.nome, 'Rua · ${rua.bairro}', rua: rua)),
                        children: <Widget>[Text(rua.nome)],
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Uma opção da lista de sugestões: rua ou bairro.
class _Sugestao {
  const _Sugestao(this.nome, this.detalhe, {this.rua});
  final String nome;
  final String detalhe;
  final Rua? rua;
}

/// Nome do local com a parte buscada em negrito.
class _Trecho extends StatelessWidget {
  const _Trecho({required this.nome, required this.busca});
  final String nome;
  final String busca;

  @override
  Widget build(BuildContext context) {
    final base = ts(14, color: AppColors.ink, lineHeight: 20);
    final termo = busca.trim();
    final inicio = normalize(nome).indexOf(normalize(termo));
    if (termo.isEmpty || inicio < 0) return Text(nome, style: base);
    final fim = math.min(nome.length, inicio + termo.length);
    return Text.rich(
      TextSpan(
        style: base,
        children: <InlineSpan>[
          TextSpan(text: nome.substring(0, inicio)),
          TextSpan(text: nome.substring(inicio, fim), style: base.copyWith(fontWeight: FontWeight.w700)),
          TextSpan(text: nome.substring(fim)),
        ],
      ),
    );
  }
}

/// Pino com lupa (opção "Digitar minha localização").
class _PinBusca extends StatelessWidget {
  const _PinBusca();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 26,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          const AppIcon('pin', color: AppColors.brand),
          Positioned(
            right: -3,
            bottom: -1,
            child: Container(
              decoration: const BoxDecoration(color: AppColors.soft, shape: BoxShape.circle),
              child: const AppIcon('search', size: 13, color: AppColors.brand),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bolinha verde pulsando (localização em tempo real).
class PontoAtivo extends StatefulWidget {
  const PontoAtivo({super.key, this.size = 8, this.borderColor});
  final double size;
  final Color? borderColor;

  @override
  State<PontoAtivo> createState() => _PontoAtivoState();
}

class _PontoAtivoState extends State<PontoAtivo> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final spread = 4 * (t < 0.5 ? t * 2 : (1 - t) * 2);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.teal,
            border: widget.borderColor != null ? Border.all(color: widget.borderColor!) : null,
            boxShadow: <BoxShadow>[BoxShadow(color: const Color(0x1A0E7C6B), spreadRadius: spread)],
          ),
        );
      },
    );
  }
}

/// Círculos pulsando em volta do carregamento do GPS.
class _PulsoGps extends StatefulWidget {
  const _PulsoGps();

  @override
  State<_PulsoGps> createState() => _PulsoGpsState();
}

class _PulsoGpsState extends State<_PulsoGps> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  Widget _anel(double fase) {
    final t = (_controller.value + fase) % 1;
    final scale = 0.8 + 1.1 * Curves.easeOut.transform(t);
    return Opacity(
      opacity: 1 - t,
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x330E7C6B), width: 2),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: <Widget>[
            _anel(0),
            _anel(0.5),
            const Spinner(size: 24, color: AppColors.teal),
          ],
        ),
      ),
    );
  }
}
