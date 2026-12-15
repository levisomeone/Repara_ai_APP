part of 'catalog_screen.dart';

/// Tela Mapa (06_Mapa).
extension _MapView on _CatalogScreenState {
  /// Destaca o card do profissional e rola só o carrossel até ele ficar no meio.
  void _focusMapCard(String id) {
    update(() => mapActive = id);
    final visible = _visiveisNoMapa;
    final index = visible.indexWhere((p) => p.id == id);
    if (index < 0 || !mapCarousel.hasClients) return;
    final position = mapCarousel.position;
    final target = 18 + index * (148 + 14) + 74 - position.viewportDimension / 2;
    mapCarousel.animateTo(
      target.clamp(0.0, position.maxScrollExtent).toDouble(),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  /// Tocou no pin de um profissional: o pin cresce, o card dele aparece no
  /// carrossel e, logo depois, o perfil abre.
  void _abrirPeloMapa(String id) {
    _focusMapCard(id);
    final pro = pros.where((p) => p.id == id).firstOrNull;
    if (pro == null) return;
    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted && screen == CatScreen.map) _openPro(pro);
    });
  }

  List<Pro> get _visiveisNoMapa {
    final lista = pros.where((p) => radius == 0 || (p.distance ?? double.infinity) <= radius).toList();
    return stableSorted(lista, (a, b) => (a.distance ?? double.infinity).compareTo(b.distance ?? double.infinity));
  }

  String _rotuloRaio(double n) {
    if (n == 0) return 'Todos';
    return n < 1 ? 'Até ${(n * 1000).round()} m' : 'Até ${n.round()} km';
  }

  Widget _mapView() {
    final visible = _visiveisNoMapa;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: _pad16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Mapa de Acopiara', style: ts(24, weight: FontWeight.w700, lineHeight: 30, letterSpacing: -0.8)),
              const SizedBox(height: 21),
              Text('Posições dos profissionais são aproximadas.', style: ts(11, color: AppColors.muted)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  AppButton(
                    minHeight: 42,
                    fontSize: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    onPressed: () => update(() => sheet = 'location'),
                    children: const <Widget>[AppIcon('gps'), Text('Usar minha localização')],
                  ),
                  if (mapPin)
                    TextLink(
                      fontSize: 11,
                      onTap: () {
                        monitorGps?.cancel();
                        monitorGps = null;
                        update(() {
                          mapPin = false;
                          radius = 0;
                          localizacao = null;
                          located = false;
                        });
                        carregarCatalogo();
                      },
                      children: const <Widget>[Text('Limpar pin')],
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Listener(
          onPointerDown: (_) => update(() => mapPointers++),
          onPointerUp: (_) => update(() => mapPointers = math.max(0, mapPointers - 1)),
          onPointerCancel: (_) => update(() => mapPointers = math.max(0, mapPointers - 1)),
          child: Container(
            height: 345,
            decoration: const BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: AppColors.border)),
            ),
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: MapaReal(
                    marcadores: <MarcadorPro>[
                      for (final p in visible)
                        if (pontos[p.id] != null)
                          MarcadorPro(
                            id: p.id,
                            ponto: pontos[p.id]!,
                            iniciais: initialsOf(p.name),
                            fotoUrl: p.photoUrl,
                          ),
                    ],
                    usuario: origem,
                    raioKm: radius,
                    ativo: mapActive,
                    onToque: _marcarPonto,
                    onPro: _abrirPeloMapa,
                  ),
                ),
                if (mapPin)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 0,
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: <Widget>[
                        for (final n in const <double>[0, 0.3, 1, 2, 5])
                          PointerInterceptor(
                            child: AppChip(
                              active: radius == n,
                              shadow: true,
                              fontSize: 11,
                              minHeight: 32,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              onTap: () => update(() => radius = n),
                              children: <Widget>[Text(_rotuloRaio(n))],
                            ),
                          ),
                      ],
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 36,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(40),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(color: Color(0x0A0F1F2A), offset: Offset(0, 3), blurRadius: 12),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const AppIcon('pin', size: 15, color: AppColors.brand),
                            const SizedBox(width: 5),
                            Text('Toque no mapa para marcar sua localização', style: ts(11, color: AppColors.brand)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: _pad16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Profissionais por perto', style: h2Style(size: 16)),
              Text('${visible.length} encontrados', style: ts(11, color: AppColors.muted)),
            ],
          ),
        ),
        SingleChildScrollView(
          controller: mapCarousel,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(18, 19, 16, 19),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: withGap(<Widget>[
                for (final p in visible)
                  SizedBox(
                    width: 148,
                    child: _card(p, compact: true, highlighted: mapActive == p.id),
                  ),
              ], 14),
            ),
          ),
        ),
      ],
    );
  }
}
