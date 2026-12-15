part of 'catalog_screen.dart';

/// Painéis "Filtrar" e "Mensagem para ...".
extension _CatalogSheets on _CatalogScreenState {
  Widget _sheetTitle(String text, {bool first = false}) => Padding(
        padding: EdgeInsets.only(top: first ? 8 : 20, bottom: 12),
        child: Text(text, style: ts(14, weight: FontWeight.w600)),
      );

  Widget _sheetChip(String label, bool active, VoidCallback onTap) => AppChip(
        active: active,
        fontSize: 11,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        onTap: onTap,
        children: <Widget>[Text(label)],
      );

  Widget _sheetFooter({required Widget left, required Widget button}) {
    return Row(
      children: <Widget>[
        left,
        const SizedBox(width: 15),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340), child: button),
          ),
        ),
      ],
    );
  }

  Widget _filtersSheet() {
    final count = _resultsFor(draft).length;
    return SheetBody(
      title: 'Filtrar',
      onClose: () => update(() => sheet = null),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _sheetTitle('Área de atuação', first: true),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final a in kAreas)
                _sheetChip(a.name, draft.area == a.name,
                    () => update(() => draft = draft.copyWith(area: draft.area == a.name ? '' : a.name))),
            ],
          ),
          _sheetTitle('Bairro'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final b in kBairros)
                _sheetChip(
                    b, draft.district == b, () => update(() => draft = draft.copyWith(district: draft.district == b ? '' : b))),
            ],
          ),
          if (located) ...<Widget>[
            _sheetTitle('Distância'),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: <Widget>[
                  for (final n in const <double>[0, 0.3, 1, 2, 5])
                    Expanded(
                      child: Pressable(
                        onTap: () => update(() => draft = draft.copyWith(radius: n)),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 36),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: draft.radius == n ? AppColors.brand : AppColors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            _rotuloRaio(n),
                            style: ts(11, color: draft.radius == n ? AppColors.white : AppColors.ink),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 6),
            child: Row(
              children: <Widget>[
                Expanded(child: Text('Somente perfis verificados', style: ts(13))),
                const SizedBox(width: 8),
                ToggleSwitch(
                  value: draft.verified,
                  semanticsLabel: 'Somente perfis verificados',
                  onChanged: (value) => update(() => draft = draft.copyWith(verified: value)),
                ),
              ],
            ),
          ),
          _sheetTitle('Ordenar'),
          for (final option in const <List<String>>[
            <String>['distance', 'Mais próximos'],
            <String>['name', 'Nome (A–Z)'],
          ])
            Pressable(
              onTap: () => update(() => draft = draft.copyWith(sort: option[0])),
              semanticsLabel: option[1],
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                child: Row(
                  children: <Widget>[
                    RadioDot(checked: draft.sort == option[0]),
                    const SizedBox(width: 12),
                    Text(option[1], style: ts(14)),
                  ],
                ),
              ),
            ),
        ],
      ),
      footer: _sheetFooter(
        left: TextLink(
          minWidth: 65,
          onTap: () => update(() => draft = const Filters()),
          children: const <Widget>[Text('Limpar')],
        ),
        button: AppButton(
          expand: true,
          fontSize: 13,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          onPressed: () {
            update(() {
              filters = draft;
              sheet = null;
            });
            navigate(CatScreen.results);
          },
          children: <Widget>[Text('Ver $count resultados'), const ArrowRight(size: 18)],
        ),
      ),
    );
  }

  Widget _messageSheet() {
    return SheetBody(
      title: 'Mensagem para ${firstName(selected.name)}',
      onClose: () => update(() => sheet = null),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Apresente o que você precisa. A conversa continua no WhatsApp.',
              style: ts(12, color: AppColors.muted, lineHeight: 22)),
          const SizedBox(height: 20),
          FieldShell(
            focusNode: messageFocus,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomRight: Radius.circular(16),
              bottomLeft: Radius.circular(3),
            ),
            focusBorderColor: AppColors.whatsapp,
            ringWidth: 0,
            borderColor: const Color(0xFFC9E9D3),
            background: const Color(0xFFE3F6EA),
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: messageCtrl,
              focusNode: messageFocus,
              minLines: 5,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              style: ts(14, lineHeight: 23),
              cursorColor: AppColors.whatsapp,
              decoration: bareInput(fontSize: 14),
              onChanged: (value) => update(() => message = value),
            ),
          ),
          const SizedBox(height: 8),
          Text('Você pode editar a mensagem antes de enviar.', style: ts(11, color: AppColors.muted, lineHeight: 18)),
        ],
      ),
      footer: _sheetFooter(
        left: TextLink(
          minWidth: 65,
          onTap: () => update(() => sheet = null),
          children: const <Widget>[Text('Cancelar')],
        ),
        button: AppButton(
          kind: ButtonKind.whatsapp,
          expand: true,
          fontSize: 13,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          onPressed: message.trim().isEmpty || opening ? null : _openWhatsApp,
          children: <Widget>[
            opening ? const Spinner() : const AppIcon('whatsapp', size: 20),
            Text(opening ? 'Abrindo…' : 'Abrir WhatsApp'),
          ],
        ),
      ),
    );
  }
}
