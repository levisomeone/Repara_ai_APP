part of 'catalog_screen.dart';

const EdgeInsets _pad16 = EdgeInsets.symmetric(horizontal: 16);

/// Tela Início (02_Inicio) e peças comuns das listas.
extension _HomeView on _CatalogScreenState {
  String get _localTexto {
    final l = localizacao;
    if (l != null && l.isMapa) return 'Ponto marcado no mapa';
    if (l != null && l.isGps) {
      final lugar = l.bairro == 'Acopiara' ? 'Acopiara' : '${l.bairro}, Acopiara';
      return '$lugar · ${l.ativa ? 'em tempo real' : 'pausada'}';
    }
    if (l != null && l.rotulo != null) return '${l.rotulo}, Acopiara';
    return '${local.isEmpty ? 'Todos os bairros' : local}, Acopiara';
  }

  Widget _homeView() {
    final nearby = stableSorted(pros, (a, b) {
      final la = a.district == local ? 1 : 0;
      final lb = b.district == local ? 1 : 0;
      if (lb != la) return lb - la;
      return (a.distance ?? double.infinity).compareTo(b.distance ?? double.infinity);
    }).take(6).toList();
    return Padding(
      padding: _pad16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _hero(),
          _areasSection(),
          _nearbySection(nearby),
        ],
      ),
    );
  }

  Widget _hero() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Text(
            'O que você precisa resolver hoje?',
            style: ts(27, weight: FontWeight.w700, color: const Color(0xFF143E4A), lineHeight: 34, letterSpacing: -0.8),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 52,
          padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCEDCE2)),
            boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x030F1F2A), offset: Offset(0, 2), blurRadius: 4)],
          ),
          child: Row(
            children: <Widget>[
              const AppIcon('search', size: 21, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Pressable(
                  onTap: () => navigate(CatScreen.search),
                  semanticsLabel: 'Buscar profissionais',
                  child: SizedBox(
                    height: 52,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Buscar eletricista, pedreiro, vazamento…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(11, color: AppColors.muted),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _filterButton(iconSize: 21),
            ],
          ),
        ),
        const SizedBox(height: 11),
        _locationChip(),
      ],
    );
  }

  Widget _filterButton({double iconSize = 24}) {
    return Pressable(
      onTap: _openFilters,
      semanticsLabel: 'Filtrar profissionais',
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(10)),
        child: Stack(
          children: <Widget>[
            Center(child: RawSvgIcon(kFilterIconSvg, size: iconSize)),
            if (filters.hasActive)
              Positioned(
                top: 5,
                right: 5,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(color: AppColors.amber, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _locationChip() {
    final l = localizacao;
    final gps = l != null && l.isGps;
    return Pressable(
      onTap: () {
        FocusScope.of(context).unfocus();
        update(() => sheet = 'location');
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(30)),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 24,
              height: 24,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  gps ? const AppIcon('gps', color: AppColors.brand) : RawSvgIcon(kPinAmberSvg),
                  if (l != null && l.isGps && l.ativa)
                    const Positioned(right: -1, top: 0, child: PontoAtivo(size: 9, borderColor: AppColors.white)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _localTexto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(11, weight: FontWeight.w500, color: AppColors.brand),
              ),
            ),
            const SizedBox(width: 9),
            Text(
              'Alterar',
              style: ts(11, weight: FontWeight.w600, color: AppColors.brand, decoration: TextDecoration.underline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _areasSection() {
    final tiles = <AreaInfo>[...kAreas, const AreaInfo('Todas', 'grid')];
    Widget tile(int index) {
      final area = tiles[index];
      return Pressable(
        scale: 0.96,
        semanticsLabel: area.name,
        onTap: () {
          queryCtrl.clear();
          update(() {
            filters = Filters(area: area.name == 'Todas' ? '' : area.name);
            query = '';
          });
          navigate(CatScreen.results);
        },
        child: Column(
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: const Color(0xFFEAF4F6), borderRadius: BorderRadius.circular(16)),
              alignment: Alignment.center,
              child: AppIcon(area.icon, size: 27, color: AppColors.brand),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 82, minHeight: index < 4 ? 15 : 30),
              child: Text(
                area.name,
                textAlign: TextAlign.center,
                style: ts(11, weight: FontWeight.w500, color: const Color(0xFF334D59), lineHeight: 15),
              ),
            ),
          ],
        ),
      );
    }

    Widget row(int start) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: withGap(<Widget>[for (var i = start; i < start + 4; i++) Expanded(child: tile(i))], 8),
        );

    return Container(
      padding: const EdgeInsets.only(top: 27, bottom: 24),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEAF0F3)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Áreas de atuação', style: h2Style()),
          const SizedBox(height: 19),
          row(0),
          const SizedBox(height: 20),
          row(4),
        ],
      ),
    );
  }

  Widget _nearbySection(List<Pro> nearby) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Perto de você', style: h2Style()),
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: TextLink(
                  fontSize: 11,
                  gap: 4,
                  minHeight: 24,
                  onTap: () => navigate(CatScreen.map),
                  children: const <Widget>[Text('Ver mapa'), AppIcon('chevron', size: 15, color: AppColors.brand)],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          if (carregando)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (erroCatalogo != null) ...<Widget>[
            MessageBanner(text: erroCatalogo!, ok: false),
            TextLink(onTap: carregarCatalogo, children: const <Widget>[Text('Tentar de novo')]),
          ] else if (nearby.isEmpty)
            Text('Ainda não há profissionais publicados.', style: pStyle(size: 13))
          else
            _proGrid(nearby, columns: 2),
          const SizedBox(height: 20),
          AppButton(
            kind: ButtonKind.secondary,
            expand: true,
            minHeight: 50,
            fontSize: 13,
            gap: 23,
            radius: 12,
            onPressed: () {
              queryCtrl.clear();
              update(() {
                query = '';
                filters = const Filters();
              });
              navigate(CatScreen.results);
            },
            children: const <Widget>[Text('Ver todos os profissionais'), ArrowRight(size: 18)],
          ),
        ],
      ),
    );
  }

  Widget _card(Pro p, {bool compact = false, bool highlighted = false}) {
    return ProCard(
      pro: p,
      saved: favorites.contains(p.id),
      compact: compact,
      highlighted: highlighted,
      onOpen: () => _openPro(p),
      onFavorite: () => _toggleFavorite(p.id),
    );
  }

  /// Grade de cards com linhas de mesma altura (.pro-grid).
  Widget _proGrid(List<Pro> list, {required int columns, double gap = 12}) {
    final rows = <Widget>[];
    for (var i = 0; i < list.length; i += columns) {
      final cells = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) cells.add(SizedBox(width: gap));
        final index = i + j;
        cells.add(
          Expanded(
            child: index < list.length
                ? FadeSlideIn(
                    key: ValueKey<String>('card-${list[index].id}'),
                    delay: Duration(milliseconds: index < 6 ? index * 40 : 0),
                    child: _card(list[index]),
                  )
                : const SizedBox.shrink(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  /// Grade que coloca quantas colunas de 170 px couberem (.results-grid).
  Widget _autoGrid(List<Pro> list) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = math.max(1, ((constraints.maxWidth + 12) / (170 + 12)).floor());
        return _proGrid(list, columns: columns);
      },
    );
  }

  /// Ícone grande dos estados vazios (.empty-icon).
  Widget _emptyIcon(String icon, double size) {
    return SizedBox(
      width: 110,
      height: 110,
      child: Stack(
        children: <Widget>[
          Container(
            decoration: const BoxDecoration(color: AppColors.subtle, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: AppIcon(icon, size: size, color: AppColors.brand),
          ),
          const Positioned(top: 9, right: 12, child: AppIcon('sparkles', size: 24, color: Color(0xFF8D6B00))),
        ],
      ),
    );
  }

  Widget _emptyState({
    required String icon,
    required double iconSize,
    required String title,
    required String text,
    required List<Widget> buttons,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: <Widget>[
          _emptyIcon(icon, iconSize),
          const SizedBox(height: 25),
          Text(title, textAlign: TextAlign.center, style: h2Style()),
          const SizedBox(height: 13),
          Text(text, textAlign: TextAlign.center, style: pStyle(size: 13)),
          for (final button in buttons) ...<Widget>[
            const SizedBox(height: 19),
            ConstrainedBox(constraints: const BoxConstraints(minWidth: 250), child: button),
          ],
        ],
      ),
    );
  }

  /// Tela Favoritos (08_Favoritos).
  Widget _favoritesView() {
    final saved = pros.where((p) => favorites.contains(p.id)).toList();
    return Padding(
      padding: _pad16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('SEMPRE À MÃO', style: ts(11, weight: FontWeight.w700, color: AppColors.brand, letterSpacing: 1.6)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text('Favoritos', style: ts(26, weight: FontWeight.w700, lineHeight: 32.5, letterSpacing: -0.8)),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFFEDF4F6), borderRadius: BorderRadius.circular(20)),
                child: Text('${favorites.length}', style: ts(11, weight: FontWeight.w600, color: AppColors.brand)),
              ),
            ],
          ),
          const SizedBox(height: 35),
          if (saved.isNotEmpty)
            _autoGrid(saved)
          else
            _emptyState(
              icon: 'heart',
              iconSize: 52,
              title: 'Você ainda não salvou ninguém',
              text: 'Toque no coração de um perfil para\nencontrá-lo facilmente por aqui.',
              buttons: <Widget>[
                AppButton(
                  onPressed: () => navigate(CatScreen.home),
                  children: const <Widget>[Text('Ver profissionais')],
                ),
              ],
            ),
        ],
      ),
    );
  }
}
