import '../../data/modo_tema.dart';
import '../../widgets/tema_escuro.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/account_store.dart';
import '../../data/catalog_data.dart';
import '../../data/models.dart';
import '../../data/text_utils.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import '../../widgets/logo_mark.dart';
import '../../widgets/sheets.dart';
import '../cliente_perfil_screen.dart';
import '../suporte_sheet.dart';
import 'galeria_documentos.dart';
import 'location_panel.dart';
import 'map_art.dart';
import 'mapa_real.dart';
import 'marcador_pro.dart';
import 'pro_card.dart';

part 'catalog_home.dart';
part 'catalog_search.dart';
part 'catalog_map.dart';
part 'catalog_profile.dart';
part 'catalog_sheets.dart';

/// Endereço público do site, usado no texto de "Compartilhar". Deixe vazio se não houver.
const String kSiteUrl = '';

enum CatScreen { home, search, results, map, favorites, profile }

/// Catálogo público (ReparaApp.tsx): Início, Busca, Resultados, Mapa, Favoritos e Perfil.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.publicProfessionals = const <Pro>[]});

  /// Perfis publicados (aprovados). Os de exemplo completam a lista.
  final List<Pro> publicProfessionals;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  List<Pro> pros = <Pro>[];

  /// Posições aproximadas para o mapa.
  Map<String, Ponto> pontos = <String, Ponto>{};
  bool carregando = false;
  String? erroCatalogo;
  int _pedido = 0;
  Ponto? _origemCarregada;

  CatScreen screen = CatScreen.home;
  CatScreen previous = CatScreen.home;
  late Pro selected;
  List<String> favorites = <String>[];

  String query = '';
  final TextEditingController queryCtrl = TextEditingController();
  final FocusNode searchFocus = FocusNode();
  final FocusNode resultsFocus = FocusNode();

  Filters filters = const Filters();
  Filters draft = const Filters();

  /// 'filters', 'location' ou 'message'.
  String? sheet;

  String local = '';
  Localizacao? localizacao;
  StreamSubscription<Position>? monitorGps;
  bool located = false;

  String toast = '';
  int toastKey = 0;
  String? undo;
  Timer? toastTimer;

  List<String> recent = <String>[];
  bool expanded = false;
  bool waVisible = false;
  bool scrolled = false;
  bool topbarSolid = false;
  bool opening = false;
  bool copied = false;
  Timer? copiedTimer;

  String message = '';
  final TextEditingController messageCtrl = TextEditingController();
  final FocusNode messageFocus = FocusNode();

  String mapActive = '';
  bool mapPin = false;
  double radius = 0;
  int mapPointers = 0;
  final ScrollController mapCarousel = ScrollController();

  bool isProvider = false;

  /// Conta quantas vezes um perfil foi aberto (faz a animação de subida rodar de novo).
  int aberturaPerfil = 0;
  int logoSpin = 0;

  ScrollController scroll = ScrollController();

  static List<Pro> _mergePros(List<Pro> published) {
    final names = published.map((p) => normalize(p.name)).toSet();
    return <Pro>[...published, ...kDemoPros.where((p) => !names.contains(normalize(p.name)))];
  }

  /// De onde medir as distâncias: GPS, ponto tocado ou centro do bairro escolhido.
  Ponto? get origem {
    final l = localizacao;
    if (l == null) return null;
    if (l.latitude != null && l.longitude != null) return Ponto(l.latitude!, l.longitude!);
    return l.modo == 'digitado' ? kBairroPontos[l.bairro] : null;
  }

  /// Na demonstração não há servidor: calcula aqui o que ele calcularia.
  void _carregarDemonstracao() {
    final de = origem;
    pontos = <String, Ponto>{};
    pros = _mergePros(widget.publicProfessionals).map((p) {
      final centro = kDemoBairroPontos[p.district] ?? kCentroAcopiara;
      final angulo = (int.tryParse(p.id) ?? 0) * 1.7;
      final ponto = Ponto(centro.latitude + math.sin(angulo) * 0.0008, centro.longitude + math.cos(angulo) * 0.0008);
      pontos[p.id] = ponto;
      return de == null ? p : p.comDistancia((distanciaKm(de, ponto) * 10).round() / 10);
    }).toList();
  }

  Future<void> carregarCatalogo() async {
    final servidor = AccountStore.instance.backend;
    if (servidor == null) {
      update(_carregarDemonstracao);
      return;
    }
    final pedido = ++_pedido;
    final de = origem;
    update(() {
      carregando = pros.isEmpty;
      erroCatalogo = null;
    });
    try {
      final lista = await servidor.buscarPrestadores(lat: de?.latitude, lng: de?.longitude);
      final posicoes = await servidor.pontosDoMapa();
      if (pedido != _pedido) return;
      _origemCarregada = de;
      update(() {
        pros = lista;
        pontos = posicoes;
        carregando = false;
      });
    } catch (error) {
      if (pedido != _pedido) return;
      update(() {
        carregando = false;
        erroCatalogo = traduzirErro(error);
      });
    }
  }

  /// Marca a posição do cliente tocando no mapa.
  void _marcarPonto(Ponto ponto) {
    monitorGps?.cancel();
    monitorGps = null;
    update(() {
      localizacao = Localizacao(
        modo: 'mapa',
        bairro: 'Acopiara',
        ativa: false,
        latitude: ponto.latitude,
        longitude: ponto.longitude,
      );
      local = '';
      located = true;
      mapPin = true;
      if (radius == 0) radius = 0.3;
    });
    carregarCatalogo();
    _notify('Local marcado. Veja quem está por perto.');
  }

  /// setState que pode ser chamado pelas partes (extensões) desta tela.
  void update(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  void initState() {
    super.initState();
    isProvider = AccountStore.instance.temPerfilDePrestador;
    final bairroDoCliente = AccountStore.instance.cliente.value.bairro;
    if (kBairros.contains(bairroDoCliente)) local = bairroDoCliente;
    favorites = AccountStore.instance.loadFavorites();
    scroll.addListener(_onScroll);
    if (AccountStore.instance.remoto) {
      carregando = true;
      AccountStore.instance.carregarReferencias(recarregar: true).then((_) => carregarCatalogo());
    } else {
      _carregarDemonstracao();
    }
  }

  @override
  void dispose() {
    monitorGps?.cancel();
    toastTimer?.cancel();
    copiedTimer?.cancel();
    scroll.dispose();
    mapCarousel.dispose();
    queryCtrl.dispose();
    searchFocus.dispose();
    resultsFocus.dispose();
    messageCtrl.dispose();
    messageFocus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!scroll.hasClients) return;
    final y = scroll.offset;
    final nowScrolled = y > 8;
    var nowWa = waVisible;
    if (screen == CatScreen.profile) {
      if (y > 80) {
        nowWa = true;
      } else if (y < 40) {
        nowWa = false;
      }
    }
    final nowSolid = y > 120;
    if (nowScrolled != scrolled || nowWa != waVisible || nowSolid != topbarSolid) {
      update(() {
        scrolled = nowScrolled;
        waVisible = nowWa;
        topbarSolid = nowSolid;
      });
    }
  }

  void navigate(CatScreen next) {
    if (next == screen) {
      if (scroll.hasClients) scroll.jumpTo(0);
      update(() {
        waVisible = false;
        topbarSolid = false;
      });
      return;
    }
    final old = scroll..removeListener(_onScroll);
    final fresh = ScrollController()..addListener(_onScroll);
    update(() {
      screen = next;
      scroll = fresh;
      waVisible = false;
      scrolled = false;
      topbarSolid = false;
      mapPointers = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    if (next == CatScreen.search) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) searchFocus.requestFocus();
      });
    }
  }

  void _irParaInicio() {
    queryCtrl.clear();
    update(() {
      query = '';
      filters = const Filters();
    });
    if (screen == CatScreen.home) {
      if (scroll.hasClients) {
        scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      }
    } else {
      update(() => logoSpin++);
      navigate(CatScreen.home);
    }
  }

  void _pausarGps() {
    monitorGps?.cancel();
    monitorGps = null;
    update(() {
      final atual = localizacao;
      if (atual != null && atual.isGps) localizacao = atual.copyWith(ativa: false);
      located = origem != null;
    });
  }

  void _assumirMonitor(StreamSubscription<Position> monitor) {
    monitor.onData((posicao) {
      if (foraDeAcopiara(posicao.latitude, posicao.longitude)) {
        _pausarGps();
        return;
      }
      update(() {
        localizacao = Localizacao(
          modo: 'gps',
          bairro: 'Acopiara',
          ativa: true,
          latitude: posicao.latitude,
          longitude: posicao.longitude,
        );
        located = true;
      });
      final antes = _origemCarregada;
      final agora = Ponto(posicao.latitude, posicao.longitude);
      if (antes == null || distanciaKm(antes, agora) > 0.1) {
        _origemCarregada = agora;
        carregarCatalogo();
      }
    });
    monitor.onError((Object _) => _pausarGps());
  }

  void _aplicarLocalizacao(Localizacao nova, StreamSubscription<Position>? monitor) {
    if ((!nova.isGps || monitor != null) && monitorGps != null && monitorGps != monitor) {
      monitorGps!.cancel();
      monitorGps = null;
    }
    if (!nova.isGps || monitor != null) {
      monitorGps = monitor;
      if (monitor != null) _assumirMonitor(monitor);
    }
    update(() {
      localizacao = nova;
      local = nova.bairro == 'Acopiara' ? '' : nova.bairro;
      located = origem != null;
      // Com uma posição conhecida (GPS, rua ou bairro), o mapa mostra o pin azul
      // e, por padrão, só quem está a até 300 m.
      if (origem != null) {
        mapPin = true;
        if (radius == 0) radius = 0.3;
      }
    });
    carregarCatalogo();
  }

  void _notify(String text, {String? undoId}) {
    toastTimer?.cancel();
    update(() {
      toast = text;
      toastKey++;
      undo = undoId;
    });
    toastTimer = Timer(const Duration(seconds: 4), () {
      update(() {
        toast = '';
        undo = null;
      });
    });
  }

  void _toggleFavorite(String id) {
    final removing = favorites.contains(id);
    update(() {
      favorites = removing ? favorites.where((n) => n != id).toList() : <String>[...favorites, id];
    });
    AccountStore.instance.saveFavorites(favorites);
    if (removing && screen == CatScreen.favorites) {
      _notify('Removido dos favoritos', undoId: id);
    } else {
      _notify(removing ? 'Removido dos favoritos' : 'Salvo nos favoritos deste aparelho');
    }
  }

  void _desfazer() {
    final id = undo;
    if (id == null) return;
    update(() {
      if (!favorites.contains(id)) favorites = <String>[...favorites, id];
      undo = null;
      toast = 'Adicionado de volta aos favoritos';
    });
    AccountStore.instance.saveFavorites(favorites);
  }

  void _openPro(Pro p) {
    final greeting =
        'Olá, ${firstName(p.name)}! Encontrei seu perfil no Repara aí! e gostaria de um orçamento de ${p.area.toLowerCase()}.';
    messageCtrl.text = greeting;
    update(() {
      if (screen != CatScreen.profile) previous = screen;
      selected = p;
      expanded = false;
      copied = false;
      message = greeting;
      aberturaPerfil++;
    });
    navigate(CatScreen.profile);
    AccountStore.instance.registrarEvento('VISUALIZACAO_PERFIL', prestador: p.id);
    _carregarDetalhes(p);
  }

  Future<void> _carregarDetalhes(Pro p) async {
    final servidor = AccountStore.instance.backend;
    if (servidor == null) return;
    try {
      final de = origem;
      final completo = await servidor.detalhar(p, lat: de?.latitude, lng: de?.longitude);
      if (!mounted || selected.id != p.id) return;
      if (completo == null) {
        _notify('Este perfil não está mais disponível.');
        navigate(previous);
        carregarCatalogo();
        return;
      }
      update(() => selected = completo);
    } catch (error) {
      _notify(traduzirErro(error));
    }
  }

  List<Pro> _resultsFor(Filters f, [String? term]) {
    final t = term ?? query;
    final nt = normalize(t);
    final list = pros
        .where((p) =>
            (f.area.isEmpty || p.area == f.area) &&
            (f.district.isEmpty || p.district == f.district) &&
            (f.radius == 0 || (p.distance ?? double.infinity) <= f.radius) &&
            (!f.verified || p.verified) &&
            (t.isEmpty || normalize('${p.name} ${p.job} ${p.area} ${p.terms}').contains(nt)))
        .toList();
    return stableSorted(list, (a, b) {
      if (f.sort == 'name') {
        final c = normalize(a.name).compareTo(normalize(b.name));
        return c != 0 ? c : a.name.compareTo(b.name);
      }
      final la = a.district == local ? 1 : 0;
      final lb = b.district == local ? 1 : 0;
      if (lb != la) return lb - la;
      return (a.distance ?? double.infinity).compareTo(b.distance ?? double.infinity);
    });
  }

  void _search([String? term, String area = '']) {
    final t = term ?? query;
    if (queryCtrl.text != t) queryCtrl.text = t;
    update(() {
      query = t;
      filters = filters.copyWith(area: area);
      if (t.isNotEmpty) recent = <String>[t, ...recent.where((x) => x != t)].take(5).toList();
    });
    FocusScope.of(context).unfocus();
    final eventos = AccountStore.instance;
    if (t.isNotEmpty) {
      eventos.registrarEvento('BUSCA', termo: t, categoria: area.isEmpty ? null : area);
    } else if (area.isNotEmpty) {
      eventos.registrarEvento('FILTRO_CATEGORIA', categoria: area);
    }
    navigate(CatScreen.results);
  }

  void _openFilters() {
    FocusScope.of(context).unfocus();
    update(() {
      draft = filters;
      sheet = 'filters';
    });
  }

  Future<void> _share() async {
    final text = 'Conheça ${selected.name}, ${selected.job} em Acopiara.';
    final link = kSiteUrl.isEmpty ? '' : ' $kSiteUrl?perfil=${selected.id}';
    try {
      await Clipboard.setData(ClipboardData(text: '$text$link'));
      _notify('Link do perfil copiado');
    } catch (_) {
      _notify('Não foi possível compartilhar. Tente novamente.');
    }
  }

  Future<void> _openWhatsApp() async {
    if (opening) return;
    final number = _numeroWhatsApp;
    if (number == null) {
      _notify('O contato ainda está carregando. Tente de novo.');
      return;
    }
    update(() => opening = true);
    _notify('Abrindo WhatsApp…');
    AccountStore.instance.registrarEvento('CONTATO_WHATSAPP', prestador: selected.id);
    final uri = Uri.parse('https://wa.me/$number?text=${Uri.encodeComponent(message)}');
    await Future<void>.delayed(const Duration(milliseconds: 600));
    var aberto = false;
    try {
      aberto = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      aberto = false;
    }
    if (!mounted) return;
    update(() {
      opening = false;
      sheet = null;
    });
    if (!aberto) _notify('Não foi possível abrir o WhatsApp.');
  }

  Future<void> _copyNumber() async {
    try {
      final numero = _numeroWhatsApp;
      if (numero == null) return;
      await Clipboard.setData(ClipboardData(text: numero));
      update(() => copied = true);
      copiedTimer?.cancel();
      copiedTimer = Timer(const Duration(seconds: 2), () => update(() => copied = false));
    } catch (_) {
      _notify('Não foi possível copiar o número.');
    }
  }

  /// Só a demonstração inventa número; do servidor vem o real.
  String? get _numeroWhatsApp {
    final real = selected.whatsapp ?? '';
    if (real.isNotEmpty) return real;
    return AccountStore.instance.remoto ? null : '558899999000${selected.id}';
  }

  Future<void> _openProviderArea() async {
    final navigator = Navigator.of(context);
    if (isProvider) {
      await navigator.pushNamed('/prestador/perfil');
    } else {
      await navigator.pushNamed('/prestador/entrar', arguments: 'criar');
    }
    update(() => isProvider = AccountStore.instance.temPerfilDePrestador);
    carregarCatalogo();
  }

  /// "Perfil": foto, nome e bairro de quem só procura prestadores.
  Future<void> _openClientProfile() async {
    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const ClientePerfilScreen()),
    );
    // Logou ou saiu da conta lá dentro, ou virou prestador: o botão do topo muda.
    update(() => isProvider = AccountStore.instance.temPerfilDePrestador);
    if (salvou != true) return;
    final bairro = AccountStore.instance.cliente.value.bairro;
    if (bairro.isNotEmpty && kBairros.contains(bairro) && localizacao == null) {
      update(() => local = bairro);
    }
    _notify('Perfil atualizado.');
  }

  void _handleBack() {
    if (sheet != null) {
      update(() => sheet = null);
      return;
    }
    if (screen == CatScreen.profile) {
      navigate(previous);
      return;
    }
    if (screen != CatScreen.home) navigate(CatScreen.home);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final safe = media.padding;
    final showHeader = screen == CatScreen.home || screen == CatScreen.map || screen == CatScreen.favorites;
    final showNav = screen != CatScreen.profile;

    return PopScope(
      canPop: sheet == null && screen == CatScreen.home,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(
          children: <Widget>[
            if (screen != CatScreen.profile)
              Positioned.fill(
                child: Column(
                  children: <Widget>[
                    if (showHeader) _buildHeader(safe),
                    Expanded(child: _buildBody(safe)),
                  ],
                ),
              )
            else
              // O perfil sobe de baixo; a chave nova faz a animação rodar a cada perfil aberto.
              Positioned.fill(
                child: PerfilSobe(
                  key: ValueKey<int>(aberturaPerfil),
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(child: _buildBody(safe)),
                      ..._profileOverlays(safe),
                    ],
                  ),
                ),
              ),
            // PointerInterceptor: no navegador, impede que o toque vá para o mapa por baixo.
            if (showNav) Positioned(left: 0, right: 0, bottom: 0, child: PointerInterceptor(child: _buildBottomNav(safe))),
            if (sheet == 'filters')
              PointerInterceptor(
                child: AnimatedSheet(onDismiss: () => update(() => sheet = null), child: _filtersSheet()),
              ),
            if (sheet == 'message')
              PointerInterceptor(
                child: AnimatedSheet(onDismiss: () => update(() => sheet = null), child: _messageSheet()),
              ),
            if (sheet == 'location')
              PointerInterceptor(
                child: LocationPanel(
                  atual: localizacao,
                  onAplicar: _aplicarLocalizacao,
                  onPausar: _pausarGps,
                  onFechar: () => update(() => sheet = null),
                ),
              ),
            if (toast.isNotEmpty) _buildToast(safe),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(EdgeInsets safe) {
    late Widget view;
    late EdgeInsets padding;
    final bottom = 105 + safe.bottom;
    switch (screen) {
      case CatScreen.home:
        view = _homeView();
        padding = EdgeInsets.only(top: 23, bottom: bottom);
        break;
      case CatScreen.search:
        view = _searchView();
        padding = EdgeInsets.only(top: safe.top + 17, bottom: bottom);
        break;
      case CatScreen.results:
        view = _resultsView();
        padding = EdgeInsets.only(top: safe.top + 17, bottom: bottom);
        break;
      case CatScreen.map:
        view = _mapView();
        padding = EdgeInsets.only(top: 23, bottom: bottom);
        break;
      case CatScreen.favorites:
        view = _favoritesView();
        padding = EdgeInsets.only(top: 23, bottom: bottom);
        break;
      case CatScreen.profile:
        view = _profileView(safe);
        padding = EdgeInsets.zero;
        break;
    }
    Widget content = SingleChildScrollView(
      controller: scroll,
      padding: padding,
      physics: mapPointers > 0 ? const NeverScrollableScrollPhysics() : null,
      child: view,
    );
    if (screen != CatScreen.profile) {
      content = FadeSlideIn(
        duration: const Duration(milliseconds: 250),
        offsetY: 5,
        curve: Curves.easeOut,
        child: content,
      );
    }
    return KeyedSubtree(key: ValueKey<CatScreen>(screen), child: content);
  }

  Widget _buildHeader(EdgeInsets safe) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 64 + safe.top,
      padding: EdgeInsets.only(top: safe.top, left: 16, right: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: const Border(bottom: BorderSide(color: Color(0xFFEDF1F3))),
        boxShadow: scrolled
            ? const <BoxShadow>[BoxShadow(color: Color(0x0A0F1F2A), offset: Offset(0, 2), blurRadius: 10)]
            : const <BoxShadow>[],
      ),
      child: Row(
        children: <Widget>[
          Transform.translate(
            offset: const Offset(-8, 0),
            child: Pressable(
              onTap: _irParaInicio,
              scale: 1,
              semanticsLabel: 'Repara aí, ir para a página inicial',
              builder: (context, pressed) => Container(
                height: 48,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: pressed ? AppColors.soft : AppColors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SpinningLogo(size: 32, spinSignal: logoSpin, pressed: pressed),
                    const SizedBox(width: 8),
                    Text(
                      'Repara aí!',
                      style: ts(16, weight: FontWeight.w700, color: AppColors.brand, lineHeight: 22, letterSpacing: -0.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          ValueListenableBuilder<bool>(
            valueListenable: ModoTema.instance.escuro,
            builder: (context, escuro, _) => Pressable(
              onTap: ModoTema.instance.alternar,
              semanticsLabel: escuro ? 'Mudar para o modo claro' : 'Mudar para o modo escuro',
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                child: Icon(escuro ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 22, color: AppColors.brand),
              ),
            ),
          ),
          Pressable(
            onTap: _openProviderArea,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    isProvider ? 'Sou prestador' : 'Ser prestador',
                    style: ts(14, weight: FontWeight.w600, color: AppColors.brand),
                  ),
                  const SizedBox(width: 4),
                  const AppIcon('chevron', size: 15, color: AppColors.brand),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav(EdgeInsets safe) {
    final homeActive = screen == CatScreen.home || screen == CatScreen.search || screen == CatScreen.results;
    final items = <Widget>[
      _navItem('Início', 'home', homeActive, () => navigate(CatScreen.home)),
      _navItem('Mapa', 'map', screen == CatScreen.map, () => navigate(CatScreen.map)),
      _navItem('Favoritos', 'heart', screen == CatScreen.favorites, () => navigate(CatScreen.favorites),
          badge: favorites.isNotEmpty ? favorites.length : null, filledWhenActive: true),
      if (isProvider)
        _navItem('Meu perfil', 'user', false, _openProviderArea)
      else
        _navItem('Perfil', 'user', false, _openClientProfile, foto: AccountStore.instance.cliente.value.foto),
    ];
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          height: 68 + safe.bottom,
          padding: EdgeInsets.only(bottom: safe.bottom),
          decoration: const BoxDecoration(
            color: Color(0xFAFFFFFF),
            border: Border(top: BorderSide(color: Color(0xFFE5ECEF))),
            boxShadow: <BoxShadow>[BoxShadow(color: Color(0x030F1F2A), offset: Offset(0, -3), blurRadius: 16)],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (final item in items)
                Flexible(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 180), child: item),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(String label, String icon, bool active, VoidCallback onTap,
      {int? badge, bool filledWhenActive = false, Uint8List? foto}) {
    final color = active ? AppColors.brand : const Color(0xFF72828C);
    return Pressable(
      onTap: onTap,
      semanticsLabel: label,
      child: SizedBox(
        height: 68,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (foto != null)
                      Container(
                        width: 25,
                        height: 25,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 1.5),
                        ),
                        child: ClipOval(child: Fotografia(child: Image.memory(foto, fit: BoxFit.cover, gaplessPlayback: true))),
                      )
                    else
                      AppIcon(icon, size: 23, color: color, filled: active && filledWhenActive),
                    const SizedBox(height: 4),
                    Text(label, style: ts(11, weight: active ? FontWeight.w700 : FontWeight.w400, color: color)),
                  ],
                ),
              ),
              if (active)
                Positioned(
                  top: 0,
                  child: Container(
                    width: 24,
                    height: 3,
                    decoration: const BoxDecoration(
                      color: AppColors.amber,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                    ),
                  ),
                ),
              if (badge != null)
                Positioned(
                  top: 8,
                  left: constraints.maxWidth / 2 + 8,
                  child: Container(
                    height: 16,
                    constraints: const BoxConstraints(minWidth: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(20)),
                    alignment: Alignment.center,
                    child: Text('$badge', style: ts(11, weight: FontWeight.w700, color: AppColors.brand, lineHeight: 16)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToast(EdgeInsets safe) {
    final width = MediaQuery.of(context).size.width;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 83 + safe.bottom,
      child: Center(
        child: FadeSlideIn(
          key: ValueKey<int>(toastKey),
          duration: const Duration(milliseconds: 200),
          offsetY: 0,
          child: Container(
            constraints: BoxConstraints(minHeight: 56, maxWidth: width - 32),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x200F1F2A), offset: Offset(0, 5), blurRadius: 20)],
            ),
            child: Semantics(
              liveRegion: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const AppIcon('check', size: 19, color: AppColors.white),
                  const SizedBox(width: 10),
                  Flexible(child: Text(toast, style: ts(11, color: AppColors.white, lineHeight: 16))),
                  if (undo != null) ...<Widget>[
                    const SizedBox(width: 10),
                    Pressable(
                      onTap: _desfazer,
                      child: Text(
                        'Desfazer',
                        style: ts(11, weight: FontWeight.w600, color: AppColors.white, decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                  const SizedBox(width: 10),
                  Pressable(
                    onTap: () => update(() => toast = ''),
                    semanticsLabel: 'Fechar aviso',
                    child: const SizedBox(
                      width: 24,
                      height: 28,
                      child: Center(child: AppIcon('x', size: 16, color: AppColors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
