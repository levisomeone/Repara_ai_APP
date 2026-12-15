import '../../widgets/tema_escuro.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../data/documentos.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/visualizador.dart';

/// Portfólio, certificados e formação que a equipe já aprovou, no perfil do
/// prestador. Tocar numa miniatura abre a imagem em tela cheia.
class GaleriaDocumentos extends StatelessWidget {
  const GaleriaDocumentos({super.key, required this.documentos});
  final List<DocumentoPro> documentos;

  static const double _largura = 132;

  @override
  Widget build(BuildContext context) {
    final itens = <ItemDeImagem>[
      for (final d in documentos)
        ItemDeImagem(
          url: d.url,
          titulo: d.titulo,
          rotulo: d.tipo.rotulo,
          descricao: d.descricao,
          verificado: true,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AppIcon('shield', size: 18, color: AppColors.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Portfólio e certificados', style: ts(14, weight: FontWeight.w600, lineHeight: 20)),
              ),
              Text('${documentos.length}', style: ts(13, weight: FontWeight.w600, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Itens conferidos pela equipe do Repara Aí. Toque para ampliar.',
            style: ts(12, color: AppColors.muted, lineHeight: 16),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: _largura + 44,
            // No computador o mouse também arrasta a lista (por padrão só o toque arrasta).
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(dragDevices: <PointerDeviceKind>{
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.stylus,
                PointerDeviceKind.trackpad,
              }),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: documentos.length,
                separatorBuilder: (context, i) => const SizedBox(width: 10),
                itemBuilder: (context, i) => _Cartao(
                  documento: documentos[i],
                  onTap: () => abrirVisualizador(context, itens, inicio: i),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cartao extends StatelessWidget {
  const _Cartao({required this.documento, required this.onTap});
  final DocumentoPro documento;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: '${documento.tipo.rotulo}: ${documento.titulo}. Toque para ampliar.',
        child: SizedBox(
          width: GaleriaDocumentos._largura,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: GaleriaDocumentos._largura,
                  height: GaleriaDocumentos._largura,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ColoredBox(
                        color: AppColors.soft,
                        child: Fotografia(child: Image.network(
                          documento.url,
                          fit: BoxFit.cover,
                          cacheWidth: 400,
                          frameBuilder: (context, filho, quadro, sincrono) => AnimatedOpacity(
                            opacity: quadro == null ? 0 : 1,
                            duration: const Duration(milliseconds: 250),
                            child: filho,
                          ),
                          errorBuilder: (context, erro, pilha) =>
                              const Center(child: AppIcon('alert', size: 24, color: AppColors.muted)),
                        )),
                      ),
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xD9FFFFFF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            documento.tipo.rotulo,
                            style: ts(10, weight: FontWeight.w700, color: AppColors.brand),
                          ),
                        ),
                      ),
                      const Positioned(
                        right: 6,
                        bottom: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: AppColors.teal, shape: BoxShape.circle),
                          child: Padding(
                            padding: EdgeInsets.all(4),
                            child: AppIcon('check', size: 12, color: AppColors.white, strokeWidth: 2.6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                documento.titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ts(12, weight: FontWeight.w600, lineHeight: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
