part of 'catalog_screen.dart';

/// Telas de Busca e de Resultados.
extension _SearchViews on _CatalogScreenState {
  /// Campo de busca com borda que acende ao focar (.search-box:focus-within).
  Widget _searchField({
    required FocusNode focusNode,
    required String hint,
    required VoidCallback onSubmit,
    required List<Widget> trailing,
    bool autofocus = false,
  }) {
    return FieldShell(
      focusNode: focusNode,
      height: 52,
      radius: 14,
      ringWidth: 4,
      ringColor: AppColors.soft,
      borderColor: const Color(0xFFCEDCE2),
      padding: const EdgeInsets.only(left: 12, right: 6),
      shadow: const <BoxShadow>[BoxShadow(color: Color(0x030F1F2A), offset: Offset(0, 2), blurRadius: 4)],
      child: Row(
        children: <Widget>[
          const AppIcon('search', size: 20, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: queryCtrl,
              focusNode: focusNode,
              autofocus: autofocus,
              textInputAction: TextInputAction.search,
              style: ts(13, color: AppColors.ink),
              cursorColor: AppColors.brand,
              decoration: bareInput(hint: hint, fontSize: 13),
              onChanged: (value) => update(() => query = value),
              onSubmitted: (_) => onSubmit(),
            ),
          ),
          ...trailing,
        ],
      ),
    );
  }

  Widget _backButton(VoidCallback onTap) => RoundIconButton(
        semanticsLabel: 'Voltar',
        onTap: onTap,
        icon: const AppIcon('arrow', color: AppColors.brand),
      );

  Widget _searchView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 12, 20),
          child: Row(
            children: <Widget>[
              _backButton(() => navigate(CatScreen.home)),
              const SizedBox(width: 2),
              Expanded(
                child: _searchField(
                  focusNode: searchFocus,
                  hint: 'De que serviço você precisa?',
                  onSubmit: () => _search(),
                  trailing: <Widget>[
                    if (query.isNotEmpty)
                      RoundIconButton(
                        semanticsLabel: 'Limpar busca',
                        onTap: () {
                          queryCtrl.clear();
                          update(() => query = '');
                        },
                        icon: const AppIcon('x', size: 18, color: AppColors.brand),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: _pad16,
          child: query.isEmpty ? _searchStart() : _suggestions(),
        ),
      ],
    );
  }

  Widget _searchStart() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Buscas recentes', style: h2Style()),
            if (recent.isNotEmpty)
              TextLink(
                onTap: () => update(() => recent = <String>[]),
                children: const <Widget>[Text('Limpar tudo')],
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (recent.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final term in recent)
                AppChip(
                  children: <Widget>[
                    Pressable(onTap: () => _search(term), child: Text(term)),
                    Pressable(
                      semanticsLabel: 'Remover busca $term',
                      onTap: () => update(() => recent = recent.where((x) => x != term).toList()),
                      child: const AppIcon('x', size: 14),
                    ),
                  ],
                ),
            ],
          )
        else
          Text('Suas próximas buscas aparecem aqui.', style: ts(12, color: AppColors.muted, lineHeight: 22)),
        const SizedBox(height: 30),
        Text('Mais procurados', style: h2Style(size: 17)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final term in kMaisProcurados)
              AppChip(
                onTap: () => _search(term),
                children: <Widget>[const AppIcon('search', size: 15), Text(term)],
              ),
          ],
        ),
      ],
    );
  }

  Widget _suggestions() {
    final matches = _resultsFor(const Filters());
    final rowDecoration = const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDF2F4))));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final p in matches)
          Pressable(
            onTap: () => _search(),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              decoration: rowDecoration,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: AppIcon(iconForArea(p.area), color: AppColors.brand),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: '${p.area} · ',
                        style: ts(14),
                        children: <InlineSpan>[
                          TextSpan(text: p.job, style: ts(14, weight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                  const AppIcon('chevron', size: 17, color: AppColors.ink),
                ],
              ),
            ),
          ),
        Pressable(
          onTap: () => _search(),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            decoration: rowDecoration,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Ver todos os resultados para “$query”',
                    style: ts(14, weight: FontWeight.w600, color: AppColors.brand),
                  ),
                ),
                const SizedBox(width: 13),
                const ArrowRight(size: 18, color: AppColors.brand),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultsView() {
    final filtered = _resultsFor(filters);
    final count = filtered.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 12, 20),
          child: Row(
            children: <Widget>[
              _backButton(() => navigate(CatScreen.home)),
              const SizedBox(width: 2),
              Expanded(
                child: _searchField(
                  focusNode: resultsFocus,
                  hint: 'Buscar profissionais',
                  onSubmit: () => _search(query, filters.area),
                  trailing: <Widget>[const SizedBox(width: 8), _filterButton()],
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 5),
          child: Row(
            children: withGap(<Widget>[
              AppChip(
                active: filters.area.isNotEmpty,
                onTap: _openFilters,
                children: <Widget>[Text('${filters.area.isEmpty ? 'Área' : filters.area}⌄')],
              ),
              AppChip(
                active: filters.district.isNotEmpty,
                onTap: _openFilters,
                children: <Widget>[Text('${filters.district.isEmpty ? 'Bairro' : filters.district}⌄')],
              ),
              if (located)
                AppChip(
                  active: filters.radius != 0,
                  onTap: _openFilters,
                  children: <Widget>[Text(filters.radius != 0 ? '${_rotuloRaio(filters.radius)}⌄' : 'Distância⌄')],
                ),
              AppChip(
                active: filters.verified,
                onTap: () => update(() => filters = filters.copyWith(verified: !filters.verified)),
                children: const <Widget>[AppIcon('shield', size: 15), Text('Só verificados')],
              ),
              AppChip(onTap: _openFilters, children: const <Widget>[Text('Ordenar⌄')]),
            ], 8),
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: _pad16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$count profissiona${count == 1 ? 'l encontrado' : 'is encontrados'}',
                      style: h2Style(size: 15),
                    ),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 228),
                      child: Text(
                        'Ordenados por ${filters.sort == 'name' ? 'nome (A–Z)' : 'distância'}',
                        style: ts(11, color: AppColors.muted, lineHeight: 17),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              TextLink(
                fontSize: 11,
                gap: 4,
                minHeight: 24,
                onTap: () => navigate(CatScreen.map),
                children: const <Widget>[Text('Ver mapa')],
              ),
            ],
          ),
        ),
        Padding(
          padding: _pad16,
          child: filtered.isNotEmpty
              ? Padding(padding: const EdgeInsets.only(top: 17), child: _autoGrid(filtered))
              : _emptyState(
                  icon: 'search',
                  iconSize: 48,
                  title: 'Nenhum profissional encontrado',
                  text: 'Tente outro bairro ou retire os filtros.',
                  buttons: <Widget>[
                    AppButton(
                      onPressed: () {
                        queryCtrl.clear();
                        update(() {
                          filters = const Filters();
                          query = '';
                        });
                      },
                      children: const <Widget>[Text('Limpar filtros')],
                    ),
                    AppButton(
                      kind: ButtonKind.secondary,
                      onPressed: () => update(() => filters = filters.copyWith(district: '')),
                      children: const <Widget>[Text('Ver todos os bairros')],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
