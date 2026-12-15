part of 'catalog_screen.dart';

/// Tela de perfil do profissional.
extension _ProfileView on _CatalogScreenState {
  static const List<String> _coverIcons = <String>['wrench', 'zap', 'brush', 'brick', 'wrench', 'zap'];

  Widget _profileView(EdgeInsets safe) {
    final p = selected;
    final coverHeight = 120 + safe.top;
    final saved = favorites.contains(p.id);
    final demo = !AccountStore.instance.remoto;
    final headline = (p.headline ?? '').isNotEmpty
        ? p.headline!
        : (demo && p.id == '1' ? 'Instalações e reparos' : (p.services.isNotEmpty ? p.services.first : ''));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: coverHeight + 52,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(left: 0, right: 0, top: 0, height: coverHeight, child: _cover()),
              Positioned(
                left: 16,
                top: coverHeight - 48,
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      ProAvatar(pro: p, size: 100, borderWidth: 4, fontSize: 28),
                      if (p.verified)
                        const Positioned(
                          bottom: 5,
                          right: 2,
                          child: VerifiedBadge(size: 25, borderWidth: 3, iconSize: 16),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(p.name, style: ts(22, weight: FontWeight.w700, lineHeight: 27.5, letterSpacing: -0.5)),
              const SizedBox(height: 4),
              if (p.full.isNotEmpty) Text(p.full, style: pStyle(size: 13, color: AppColors.muted)),
              const SizedBox(height: 12),
              Text(<String>[p.job, if (headline.isNotEmpty) headline].join(' · '),
                  style: ts(14, weight: FontWeight.w500, color: AppColors.secondary, lineHeight: 22)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1.5),
                    child: AppIcon('pin', size: 16, color: AppColors.muted),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      <String>[
                        '${p.district}, Acopiara',
                        if (p.distance != null) 'a ${formatDistancia(p.distance)} de você',
                      ].join(' · '),
                      style: ts(11, color: AppColors.muted, lineHeight: 19),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  AreaTag(p.area),
                  if (p.verified)
                    _softTag(children: const <Widget>[
                      AppIcon('check', size: 13, color: AppColors.brand),
                      Text('Perfil verificado'),
                    ]),
                  if (p.mei != false) _softTag(outline: true, children: const <Widget>[Text('MEI')]),
                ],
              ),
              if (demo) ...<Widget>[
                const SizedBox(height: 8),
                Text('No Repara aí! desde out/2026', style: ts(11, color: AppColors.muted, lineHeight: 22)),
              ],
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppButton(
                      kind: ButtonKind.outline,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      onPressed: () => _toggleFavorite(p.id),
                      children: <Widget>[
                        AppIcon('heart', size: 19, filled: saved),
                        Text(saved ? 'Salvo' : 'Salvar'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      kind: ButtonKind.outline,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      onPressed: _share,
                      children: const <Widget>[AppIcon('share', size: 19), Text('Compartilhar')],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ...withGap(_profileSections(p), 12, axis: Axis.vertical),
            ],
          ),
        ),
        const SizedBox(height: 154),
      ],
    );
  }

  Widget _cover() {
    return LayoutBuilder(
      builder: (context, constraints) => Container(
        clipBehavior: Clip.hardEdge,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[AppColors.brand, AppColors.teal],
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              top: 0,
              width: constraints.maxWidth,
              height: 160,
              child: Transform.rotate(
                angle: -20 * math.pi / 180,
                child: Opacity(
                  opacity: 0.08,
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: 0,
                    maxWidth: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.all(50),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: withGap(<Widget>[
                          for (final icon in _coverIcons) AppIcon(icon, size: 60, color: AppColors.white),
                        ], 48),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _softTag({required List<Widget> children, bool outline = false}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: outline ? AppColors.white : AppColors.soft,
        borderRadius: BorderRadius.circular(20),
        border: outline ? Border.all(color: AppColors.border) : null,
      ),
      child: DefaultTextStyle(
        style: ts(11, weight: FontWeight.w500, color: outline ? AppColors.secondary : AppColors.brand),
        child: Row(mainAxisSize: MainAxisSize.min, children: withGap(children, 4)),
      ),
    );
  }

  Widget _section(String title, List<Widget> children, {EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: h2Style()),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _profileChip(List<Widget> children) => AppChip(
        background: AppColors.subtle,
        fontSize: 11,
        minHeight: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        children: children,
      );

  List<Widget> _profileSections(Pro p) {
    final first = firstName(p.name);
    // Perfil real mostra só o que o profissional escreveu; o texto pronto é da demonstração.
    final demo = !AccountStore.instance.remoto;
    final about = !demo
        ? (p.about ?? 'Carregando…')
        : (p.about ?? '').isNotEmpty
            ? p.about!
            : 'Olá! Sou $first, ${p.job.toLowerCase()} em Acopiara. Trabalho com dedicação, cuidado e compromisso '
                'para resolver o que você precisa.'
                '${expanded ? ' Tenho experiência em serviços residenciais e comerciais. Atendo com organização, '
                    'respeito à sua casa e orçamento transparente. Vamos conversar sobre seu projeto?' : ''}';
    void abrirNoMapa() {
      update(() => mapActive = p.id);
      navigate(CatScreen.map);
    }

    final posicaoNoMapa = pontos[p.id];
    final neighborhoods = p.neighborhoods.isNotEmpty
        ? p.neighborhoods
        : (demo ? <String>[p.district, if (p.district != 'Centro') 'Centro', 'Bairros próximos'] : <String>[p.district]);
    final numero = _numeroWhatsApp;
    final phone = demo ? '(88) 9 9999-000${p.id}' : (numero == null ? 'Carregando…' : formatWhatsapp(numero));
    final similar = pros.where((x) => x.id != p.id).take(3).toList();

    return <Widget>[
      if (about.isNotEmpty)
        _section('Sobre', <Widget>[
          Text(about, style: pStyle(size: 14, lineHeight: 22)),
          if (demo)
            TextLink(
              minHeight: 30,
              onTap: () => update(() => expanded = !expanded),
              children: <Widget>[Text(expanded ? 'ver menos' : 'ver mais')],
            ),
        ]),
      if (p.services.isNotEmpty)
        _section('Serviços oferecidos', <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final s in p.services) _profileChip(<Widget>[Text(s)])
            ],
          ),
        ]),
      if (p.qualifications.isNotEmpty || p.documentos.isNotEmpty)
        _section('Qualificações', <Widget>[
          for (var i = 0; i < p.qualifications.length; i++)
            Container(
              constraints: const BoxConstraints(minHeight: 44),
              decoration: BoxDecoration(
                border: i < p.qualifications.length - 1 ? const Border(bottom: BorderSide(color: AppColors.border)) : null,
              ),
              child: Row(
                children: <Widget>[
                  const AppIcon('award', size: 20, color: AppColors.brand),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p.qualifications[i], style: ts(14, weight: FontWeight.w500))),
                ],
              ),
            ),
          if (p.documentos.isNotEmpty) GaleriaDocumentos(documentos: p.documentos),
        ]),
      if (p.serves.isNotEmpty)
        _section('Atende', <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final item in p.serves)
                _profileChip(<Widget>[
                  AppIcon(item == 'Casas' ? 'house' : (item == 'Comércios' ? 'building' : 'map'), size: 16),
                  Text(item),
                ]),
            ],
          ),
        ]),
      _section('Área de atuação', <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final item in neighborhoods) _profileChip(<Widget>[Text(item)])
          ],
        ),
        const SizedBox(height: 15),
        Pressable(
          onTap: abrirNoMapa,
          semanticsLabel: 'Ver no mapa',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 160,
              width: double.infinity,
              child: Stack(
                children: <Widget>[
                  // Recorte do mapa real, com o pin do profissional. Sem posição
                  // conhecida (modo demonstração), volta ao desenho ilustrativo.
                  Positioned.fill(
                    child: posicaoNoMapa == null ? MapArt(active: p.id) : MiniMapaPro(ponto: posicaoNoMapa),
                  ),
                  if (posicaoNoMapa != null)
                    Positioned.fill(
                      // No navegador, o mapa por baixo roubaria o toque.
                      child: PointerInterceptor(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: abrirNoMapa,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 12,
                    // Em cima: embaixo ficaria sobre o crédito do mapa (OpenStreetMap).
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text('Ver no mapa', style: ts(12, weight: FontWeight.w600, color: AppColors.brand)),
                          const SizedBox(width: 7),
                          const AppIcon('chevron', size: 16, color: AppColors.brand),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ]),
      _section('Contato', <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(child: Text(phone, style: ts(14, weight: FontWeight.w700))),
            TextLink(
              onTap: _copyNumber,
              children: <Widget>[
                AppIcon(copied ? 'check' : 'copy', size: 16),
                Text(copied ? 'Copiado' : 'Copiar'),
              ],
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextLink(
            onTap: () {
              FocusScope.of(context).unfocus();
              update(() => sheet = 'message');
            },
            children: const <Widget>[
              Text('Editar mensagem antes de enviar'),
              AppIcon('chevron', size: 15, color: AppColors.brand),
            ],
          ),
        ),
        Text('Exibido com autorização do profissional (LGPD).', style: ts(11, color: AppColors.muted, lineHeight: 17)),
        if (!demo)
          TextLink(
            onTap: () => abrirSuporte(context, denunciado: p),
            children: const <Widget>[Text('Denunciar este perfil')],
          ),
      ]),
      _section(
        'Perfis semelhantes',
        <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 16, bottom: 6),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: withGap(<Widget>[
                  for (final x in similar) SizedBox(width: 148, child: _card(x, compact: true)),
                ], 12),
              ),
            ),
          ),
        ],
        padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      ),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const AppIcon('info', size: 21, color: AppColors.muted),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                'O Repara aí! só conecta você ao profissional. Preço, pagamento e prazo são combinados diretamente entre vocês.',
                style: ts(12, color: AppColors.muted, lineHeight: 20),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// Barra do topo do perfil e o botão flutuante do WhatsApp.
  List<Widget> _profileOverlays(EdgeInsets safe) {
    final saved = favorites.contains(selected.id);
    Widget roundButton(Widget icon, String label, VoidCallback onTap) => RoundIconButton(
          background: const Color(0xE6FFFFFF),
          semanticsLabel: label,
          onTap: onTap,
          icon: icon,
        );
    return <Widget>[
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 64 + safe.top,
          padding: EdgeInsets.fromLTRB(16, safe.top + 10, 16, 10),
          decoration: BoxDecoration(
            color: topbarSolid ? AppColors.white : AppColors.transparent,
            boxShadow: topbarSolid
                ? const <BoxShadow>[BoxShadow(color: Color(0x0A0F1F2A), offset: Offset(0, 2), blurRadius: 8)]
                : const <BoxShadow>[],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              roundButton(const AppIcon('arrow', color: AppColors.brand), 'Voltar', () => navigate(previous)),
              Flexible(
                child: Text(
                  topbarSolid ? selected.name : '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(15, weight: FontWeight.w700),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  roundButton(const AppIcon('share', size: 20, color: AppColors.brand), 'Compartilhar perfil', _share),
                  const SizedBox(width: 8),
                  roundButton(
                    AppIcon('heart', size: 21, filled: saved, color: AppColors.brand),
                    'Salvar perfil',
                    () => _toggleFavorite(selected.id),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 58 + safe.bottom,
        child: Center(
          child: IgnorePointer(
            ignoring: !waVisible,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: waVisible ? 1 : 0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                offset: waVisible ? Offset.zero : const Offset(0, 0.43),
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  scale: waVisible ? 1 : 0.96,
                  child: Pressable(
                    onTap: _openWhatsApp,
                    scale: 0.97,
                    builder: (context, pressed) => Container(
                      height: 56,
                      constraints: BoxConstraints(
                        minWidth: 286,
                        maxWidth: MediaQuery.of(context).size.width - 48,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 23),
                      decoration: BoxDecoration(
                        color: pressed ? AppColors.whatsappDark : AppColors.whatsapp,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x2EFFFFFF)),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(color: Color(0x590D8548), offset: Offset(0, 8), blurRadius: 20),
                          BoxShadow(color: Color(0x260F1F2A), offset: Offset(0, 2), blurRadius: 6),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          opening
                              ? const Spinner(color: AppColors.white)
                              : const AppIcon('whatsapp', size: 22, color: AppColors.white),
                          const SizedBox(width: 10),
                          Text(
                            opening ? 'Abrindo…' : 'Contato por WhatsApp',
                            style: ts(15, weight: FontWeight.w600, color: AppColors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}
