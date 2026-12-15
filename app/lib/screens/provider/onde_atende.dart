import 'package:flutter/material.dart';

import '../../data/catalog_data.dart';
import '../../data/text_utils.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/inputs.dart';
import 'public_fields.dart';

const List<(String, String)> _grupos = <(String, String)>[
  ('BAIRRO', 'Bairros'),
  ('DISTRITO', 'Distritos'),
  ('SITIO', 'Sítios e zona rural'),
];

/// Tipo da localidade; o que o servidor não classificou conta como bairro.
String _tipoDe(String nome) {
  final tipo = kLocalidadeTipo[nome];
  return tipo == 'DISTRITO' || tipo == 'SITIO' ? tipo! : 'BAIRRO';
}

/// Separa as localidades por tipo (bairro, distrito, sítio). Grupos vazios não aparecem.
List<(String, List<String>)> localidadesAgrupadas(Iterable<String> nomes) {
  final lista = nomes.toList();
  return <(String, List<String>)>[
    for (final (tipo, rotulo) in _grupos)
      (
        rotulo,
        <String>[
          for (final n in lista)
            if (_tipoDe(n) == tipo) n
        ]
      ),
  ].where((g) => g.$2.isNotEmpty).toList();
}

/// Etiquetas de localidades, em grupos (Bairros, Distritos, Sítios e zona rural).
/// Serve para escolher um só (bairro base) ou vários (bairros atendidos).
class SeletorLocalidades extends StatelessWidget {
  const SeletorLocalidades({super.key, required this.opcoes, required this.selecionadas, required this.onTap});

  final List<String> opcoes;
  final Set<String> selecionadas;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final grupos = localidadesAgrupadas(opcoes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < grupos.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 12),
          // Com um grupo só, o rótulo não ajuda em nada.
          if (grupos.length > 1) ...<Widget>[
            Text(grupos[i].$1, style: ts(12, weight: FontWeight.w600, color: AppColors.muted, lineHeight: 16)),
            const SizedBox(height: 6),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final nome in grupos[i].$2)
                AppChip(
                  active: selecionadas.contains(nome),
                  onTap: () => onTap(nome),
                  children: <Widget>[Flexible(child: Text(nome))],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// "Onde você atende": casas, comércios, zona rural, e os bairros, distritos e
/// sítios que o prestador cobre. Usa os mesmos dados do [CamposPublicosController].
class OndeAtendeCampos extends StatefulWidget {
  const OndeAtendeCampos({
    super.key,
    required this.controller,
    required this.onChanged,
    this.mostrarErros = false,
    this.exigirAtende = false,
    this.titulo = 'Onde você atende',
  });

  final CamposPublicosController controller;
  final VoidCallback onChanged;
  final bool mostrarErros;
  final bool exigirAtende;
  final String? titulo;

  @override
  State<OndeAtendeCampos> createState() => _OndeAtendeCamposState();
}

class _OndeAtendeCamposState extends State<OndeAtendeCampos> {
  final TextEditingController _outra = TextEditingController();
  final FocusNode _outraFoco = FocusNode();
  String? _erroOutra;

  CamposPublicosController get c => widget.controller;

  @override
  void dispose() {
    _outra.dispose();
    _outraFoco.dispose();
    super.dispose();
  }

  void _mudou(VoidCallback acao) {
    setState(acao);
    widget.onChanged();
  }

  void _alternarLocal(String nome) {
    _mudou(() {
      if (c.bairrosAtendidos.contains(nome)) {
        c.bairrosAtendidos.remove(nome);
        _erroOutra = null;
      } else if (c.bairrosAtendidos.length >= kMaxBairrosAtendidos) {
        _erroOutra = 'Você pode marcar até $kMaxBairrosAtendidos lugares.';
      } else {
        c.bairrosAtendidos.add(nome);
        _erroOutra = null;
      }
    });
  }

  void _adicionarOutra() {
    final nome = _outra.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (nome.isEmpty) return;
    String? erro;
    if (nome.length < 2 || nome.length > 40) {
      erro = 'Use de 2 a 40 letras.';
    } else if (c.bairrosAtendidos.any((b) => normalize(b) == normalize(nome))) {
      erro = 'Este lugar já está na lista.';
    } else if (c.bairrosAtendidos.length >= kMaxBairrosAtendidos) {
      erro = 'Você pode marcar até $kMaxBairrosAtendidos lugares.';
    }
    if (erro != null) {
      setState(() => _erroOutra = erro);
      return;
    }
    // Se o nome já existe na lista do app, usa a grafia dela.
    final conhecido = kBairros.where((b) => normalize(b) == normalize(nome)).firstOrNull;
    _outra.clear();
    _mudou(() {
      c.bairrosAtendidos.add(conhecido ?? nome);
      _erroOutra = null;
    });
  }

  Widget _rotulo(String texto, {String? sufixo}) => FieldLabel(texto, suffix: sufixo);

  @override
  Widget build(BuildContext context) {
    final erros = c.errosOndeAtende(exigirAtende: widget.exigirAtende);
    // O que ele digitou e não está na lista do app aparece à parte, para poder tirar.
    final extras = c.bairrosAtendidos.where((b) => !kBairros.contains(b)).toList();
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
          if (widget.titulo != null) ...<Widget>[
            Text(widget.titulo!, style: ts(16, weight: FontWeight.w700, lineHeight: 24)),
            const SizedBox(height: 12),
          ],
          _rotulo('Você atende em'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (opcao, icone) in const <(String, String)>[
                ('Casas', 'house'),
                ('Comércios', 'building'),
                ('Zona rural', 'map'),
              ])
                AppChip(
                  active: c.atende.contains(opcao),
                  onTap: () => _mudou(() => c.atende.contains(opcao) ? c.atende.remove(opcao) : c.atende.add(opcao)),
                  children: <Widget>[
                    AppIcon(icone, size: 15, color: c.atende.contains(opcao) ? AppColors.white : AppColors.secondary),
                    Text(opcao),
                  ],
                ),
            ],
          ),
          FieldErrorText(widget.mostrarErros ? erros['atende'] : null),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(child: _rotulo('Bairros e localidades que você atende')),
              Text('${c.bairrosAtendidos.length} de $kMaxBairrosAtendidos',
                  style: ts(12, weight: FontWeight.w600, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Marque todos os lugares aonde você vai. Quem mora em zona rural busca por distrito e sítio.',
            style: ts(12, color: AppColors.muted, lineHeight: 16),
          ),
          const SizedBox(height: 10),
          SeletorLocalidades(
            opcoes: kBairros,
            selecionadas: c.bairrosAtendidos.toSet(),
            onTap: _alternarLocal,
          ),
          if (extras.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text('Outras localidades', style: ts(12, weight: FontWeight.w600, color: AppColors.muted, lineHeight: 16)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final nome in extras)
                  AppChip(
                    active: true,
                    onTap: () => _alternarLocal(nome),
                    children: <Widget>[
                      Flexible(child: Text(nome)),
                      const AppIcon('x', size: 13, color: AppColors.white),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          _rotulo('Não achou o lugar?', sufixo: '(sítio, distrito, comunidade)'),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: ControlField(
                  controller: _outra,
                  focusNode: _outraFoco,
                  hint: 'Ex.: Sítio Barra Nova',
                  maxLength: 40,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  invalid: _erroOutra != null,
                  onChanged: (_) => setState(() => _erroOutra = null),
                ),
              ),
              const SizedBox(width: 8),
              AppButton(
                kind: ButtonKind.outline,
                minHeight: 48,
                radius: 12,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onPressed: _outra.text.trim().isEmpty ? null : _adicionarOutra,
                children: const <Widget>[Text('Adicionar')],
              ),
            ],
          ),
          FieldErrorText(_erroOutra),
        ],
      ),
    );
  }
}
