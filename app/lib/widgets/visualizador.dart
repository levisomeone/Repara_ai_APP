import 'tema_escuro.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'common.dart';

/// Uma imagem para mostrar em tela cheia, com a legenda que a acompanha.
class ItemDeImagem {
  const ItemDeImagem({
    required this.url,
    required this.titulo,
    this.rotulo,
    this.descricao,
    this.verificado = false,
    this.aviso,
  });

  final String url;
  final String titulo;

  /// Tipo do item ("Certificado", "Portfólio"...).
  final String? rotulo;
  final String? descricao;

  /// Mostra o selo "Verificado pela equipe".
  final bool verificado;

  /// Texto de situação (usado quando o próprio prestador confere seus itens).
  final String? aviso;
}

/// Abre as imagens em tela cheia: deslizar troca de item; pinça (ou a roda do
/// mouse) aproxima; toque duplo alterna o zoom.
Future<void> abrirVisualizador(BuildContext context, List<ItemDeImagem> itens, {int inicio = 0}) {
  if (itens.isEmpty) return Future<void>.value();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: const Color(0xFA050B0F),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (dialogContext, animation, secondaryAnimation) =>
        _Visualizador(itens: itens, inicio: inicio.clamp(0, itens.length - 1)),
    transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
      final curva = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curva,
        child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(curva), child: child),
      );
    },
  );
}

class _Visualizador extends StatefulWidget {
  const _Visualizador({required this.itens, required this.inicio});
  final List<ItemDeImagem> itens;
  final int inicio;

  @override
  State<_Visualizador> createState() => _VisualizadorState();
}

class _VisualizadorState extends State<_Visualizador> {
  late final PageController _paginas = PageController(initialPage: widget.inicio);
  late int _atual = widget.inicio;
  bool _ampliado = false;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _ir(int pagina) {
    if (pagina < 0 || pagina >= widget.itens.length) return;
    _paginas.animateToPage(pagina, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final itens = widget.itens;
    final item = itens[_atual];
    final media = MediaQuery.of(context);
    return Material(
      type: MaterialType.transparency,
      // No navegador, sem isto o toque vai para o mapa que está atrás do perfil.
      child: PointerInterceptor(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        itens.length > 1 ? '${_atual + 1} de ${itens.length}' : '',
                        style: ts(14, weight: FontWeight.w600, color: const Color(0xCCFFFFFF)),
                      ),
                    ),
                    RoundIconButton(
                      semanticsLabel: 'Fechar',
                      onTap: () => Navigator.of(context).pop(),
                      icon: const AppIcon('x', size: 22, color: AppColors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    ScrollConfiguration(
                      // No computador o mouse também arrasta (por padrão só o toque arrasta).
                      behavior: ScrollConfiguration.of(context).copyWith(dragDevices: <PointerDeviceKind>{
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.stylus,
                        PointerDeviceKind.trackpad,
                      }),
                      child: PageView.builder(
                        controller: _paginas,
                        itemCount: itens.length,
                        physics: _ampliado ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
                        onPageChanged: (pagina) => setState(() {
                          _atual = pagina;
                          _ampliado = false;
                        }),
                        itemBuilder: (context, indice) => _PaginaComZoom(
                          key: ValueKey<String>(itens[indice].url),
                          url: itens[indice].url,
                          descricao: itens[indice].titulo,
                          aoAmpliar: (ampliado) {
                            if (indice == _atual && ampliado != _ampliado) {
                              setState(() => _ampliado = ampliado);
                            }
                          },
                        ),
                      ),
                    ),
                    if (itens.length > 1 && (kIsWeb || media.size.width >= 600)) ...<Widget>[
                      Positioned(left: 8, child: _Seta(esquerda: true, ativa: _atual > 0, onTap: () => _ir(_atual - 1))),
                      Positioned(
                        right: 8,
                        child: _Seta(esquerda: false, ativa: _atual < itens.length - 1, onTap: () => _ir(_atual + 1)),
                      ),
                    ],
                  ],
                ),
              ),
              _Legenda(item: item),
              if (itens.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (var i = 0; i < itens.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _atual ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _atual ? AppColors.white : const Color(0x66FFFFFF),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                )
              else
                const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class _Seta extends StatelessWidget {
  const _Seta({required this.esquerda, required this.ativa, required this.onTap});
  final bool esquerda;
  final bool ativa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: ativa ? 1 : 0.25,
      child: Pressable(
        onTap: ativa ? onTap : null,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
          child: Transform.rotate(
            angle: esquerda ? 3.14159265 : 0,
            child: const AppIcon('chevron', size: 22, color: AppColors.white),
          ),
        ),
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.item});
  final ItemDeImagem item;

  @override
  Widget build(BuildContext context) {
    final descricao = item.descricao;
    final aviso = item.aviso;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 560),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (item.rotulo != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(999)),
                  child: Text(item.rotulo!, style: ts(12, weight: FontWeight.w600, color: AppColors.white)),
                ),
              if (item.verificado)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const AppIcon('shield', size: 16, color: Color(0xFF6FE0C5)),
                    const SizedBox(width: 5),
                    Text('Verificado pela equipe', style: ts(12, weight: FontWeight.w600, color: const Color(0xFF6FE0C5))),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(item.titulo, style: ts(17, weight: FontWeight.w600, color: AppColors.white, lineHeight: 24)),
          if (descricao != null && descricao.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(descricao, style: ts(14, color: const Color(0xD9FFFFFF), lineHeight: 21)),
          ],
          if (aviso != null && aviso.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(aviso, style: ts(13, color: const Color(0xFFFFD66B), lineHeight: 19)),
          ],
        ],
      ),
    );
  }
}

/// Uma imagem que dá para aproximar e arrastar.
class _PaginaComZoom extends StatefulWidget {
  const _PaginaComZoom({super.key, required this.url, required this.descricao, required this.aoAmpliar});
  final String url;
  final String descricao;
  final ValueChanged<bool> aoAmpliar;

  @override
  State<_PaginaComZoom> createState() => _PaginaComZoomState();
}

class _PaginaComZoomState extends State<_PaginaComZoom> with SingleTickerProviderStateMixin {
  final TransformationController _transformacao = TransformationController();
  late final AnimationController _animacao = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Offset _toque = Offset.zero;

  double get _escala => _transformacao.value.getMaxScaleOnAxis();

  @override
  void initState() {
    super.initState();
    _transformacao.addListener(() => widget.aoAmpliar(_escala > 1.02));
  }

  @override
  void dispose() {
    _animacao.dispose();
    _transformacao.dispose();
    super.dispose();
  }

  void _alternarZoom() {
    final inicio = _transformacao.value.clone();
    final Matrix4 fim;
    if (_escala > 1.02) {
      fim = Matrix4.identity();
    } else {
      const alvo = 2.5;
      fim = Matrix4.identity()
        ..translateByDouble(-_toque.dx * (alvo - 1), -_toque.dy * (alvo - 1), 0, 1)
        ..scaleByDouble(alvo, alvo, 1, 1);
    }
    final curva = CurvedAnimation(parent: _animacao, curve: Curves.easeOutCubic);
    final animacao = Matrix4Tween(begin: inicio, end: fim).animate(curva);
    void passo() => _transformacao.value = animacao.value;
    _animacao
      ..removeListener(passo)
      ..addListener(passo)
      ..forward(from: 0).whenComplete(() => _animacao.removeListener(passo));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTapDown: (detalhes) => _toque = detalhes.localPosition,
      onDoubleTap: _alternarZoom,
      child: InteractiveViewer(
        transformationController: _transformacao,
        minScale: 1,
        maxScale: 5,
        child: Center(
          child: Semantics(
            image: true,
            label: widget.descricao,
            child: Fotografia(child: Image.network(
              widget.url,
              fit: BoxFit.contain,
              loadingBuilder: (context, filho, progresso) {
                if (progresso == null) return filho;
                return const SizedBox(
                  width: 120,
                  height: 120,
                  child: Center(child: Spinner(color: AppColors.white)),
                );
              },
              errorBuilder: (context, erro, pilha) => Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Não foi possível abrir esta imagem.',
                  textAlign: TextAlign.center,
                  style: ts(14, color: const Color(0xCCFFFFFF)),
                ),
              ),
            )),
          ),
        ),
      ),
    );
  }
}
