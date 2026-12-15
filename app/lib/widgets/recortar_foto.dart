import 'tema_escuro.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme.dart';
import 'app_icon.dart';
import 'common.dart';

/// Maior tamanho aceito para a foto recortada (o bucket "avatares" recusa mais de 2 MB).
const int kMaxBytesFotoRecortada = 1500 * 1024;

/// Abre a tela de enquadramento: a pessoa arrasta e dá zoom até a foto ficar como
/// quer dentro do círculo. Devolve um PNG quadrado de [tamanho] pixels, ou nulo se
/// ela cancelar.
Future<Uint8List?> recortarFoto(
  BuildContext context,
  Uint8List bytes, {
  int tamanho = 512,
  String titulo = 'Ajuste sua foto',
}) {
  return Navigator.of(context).push<Uint8List>(
    MaterialPageRoute<Uint8List>(
      fullscreenDialog: true,
      builder: (_) => TelaRecorteFoto(bytes: bytes, tamanho: tamanho, titulo: titulo),
    ),
  );
}

const double _zoomMaximo = 4;

class TelaRecorteFoto extends StatefulWidget {
  const TelaRecorteFoto({super.key, required this.bytes, this.tamanho = 512, this.titulo = 'Ajuste sua foto'});
  final Uint8List bytes;
  final int tamanho;
  final String titulo;

  @override
  State<TelaRecorteFoto> createState() => _TelaRecorteFotoState();
}

class _TelaRecorteFotoState extends State<TelaRecorteFoto> {
  final TransformationController _transformacao = TransformationController();
  final GlobalKey _chaveRecorte = GlobalKey();

  Size? _imagem;
  String? _erro;
  bool _gerando = false;
  double _zoom = 1;
  double _lado = 0;
  Size _filho = Size.zero;

  @override
  void initState() {
    super.initState();
    _abrirImagem();
  }

  @override
  void dispose() {
    _transformacao.dispose();
    super.dispose();
  }

  Future<void> _abrirImagem() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final quadro = await codec.getNextFrame();
      final tamanho = Size(quadro.image.width.toDouble(), quadro.image.height.toDouble());
      quadro.image.dispose();
      codec.dispose();
      if (mounted) setState(() => _imagem = tamanho);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não foi possível abrir esta imagem. Escolha outra foto.');
    }
  }

  /// Ajusta o tamanho do filho (a imagem inteira, cobrindo o quadrado) e centraliza.
  void _preparar(double lado) {
    final imagem = _imagem!;
    if (_lado == lado && _filho != Size.zero) return;
    final primeira = _filho == Size.zero;
    final escala = lado / (imagem.width < imagem.height ? imagem.width : imagem.height);
    _lado = lado;
    _filho = Size(imagem.width * escala, imagem.height * escala);
    if (primeira) {
      _transformacao.value = _matriz(1, -(_filho.width - lado) / 2, -(_filho.height - lado) / 2);
    }
  }

  Matrix4 _matriz(double zoom, double tx, double ty) {
    // Não deixa mostrar fora da imagem: o círculo sempre fica preenchido.
    final x = tx.clamp(_lado - _filho.width * zoom, 0.0).toDouble();
    final y = ty.clamp(_lado - _filho.height * zoom, 0.0).toDouble();
    return Matrix4(zoom, 0, 0, 0, 0, zoom, 0, 0, 0, 0, 1, 0, x, y, 0, 1);
  }

  void _aplicarZoom(double zoom) {
    final centro = Offset(_lado / 2, _lado / 2);
    final cena = _transformacao.toScene(centro);
    _transformacao.value = _matriz(zoom, centro.dx - zoom * cena.dx, centro.dy - zoom * cena.dy);
    setState(() => _zoom = zoom);
  }

  Future<Uint8List> _renderizar(int lado) async {
    final fronteira = _chaveRecorte.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final imagem = await fronteira.toImage(pixelRatio: lado / _lado);
    final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
    imagem.dispose();
    if (dados == null) throw StateError('sem dados');
    return dados.buffer.asUint8List();
  }

  Future<void> _confirmar() async {
    if (_gerando) return;
    setState(() {
      _gerando = true;
      _erro = null;
    });
    try {
      // Se a imagem ficar pesada, tenta de novo menor.
      var lado = widget.tamanho;
      var png = await _renderizar(lado);
      while (png.length > kMaxBytesFotoRecortada && lado > 256) {
        lado = (lado * 0.75).round();
        png = await _renderizar(lado);
      }
      if (mounted) Navigator.of(context).pop(png);
    } catch (_) {
      if (mounted) {
        setState(() {
          _gerando = false;
          _erro = 'Não foi possível recortar a foto. Tente de novo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final imagem = _imagem;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1317),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 56,
              child: Row(
                children: <Widget>[
                  const SizedBox(width: 4),
                  RoundIconButton(
                    semanticsLabel: 'Cancelar',
                    onTap: () => Navigator.of(context).pop(),
                    icon: const AppIcon('x', size: 22, color: AppColors.white),
                  ),
                  Expanded(
                    child: Text(
                      widget.titulo,
                      textAlign: TextAlign.center,
                      style: ts(16, weight: FontWeight.w600, color: AppColors.white),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, caixa) {
                  final largura = caixa.maxWidth - 32;
                  final altura = caixa.maxHeight - 200;
                  final lado = (largura < altura ? largura : altura).clamp(160.0, 420.0).toDouble();
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: caixa.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            'Arraste para posicionar. Use o zoom para escolher o enquadramento.',
                            textAlign: TextAlign.center,
                            style: ts(13, color: const Color(0xFFB6C4CB), lineHeight: 19),
                          ),
                          const SizedBox(height: 16),
                          if (imagem != null) _area(imagem, lado) else _carregando(lado),
                          const SizedBox(height: 16),
                          if (imagem != null) _controleDeZoom(lado),
                          if (_erro != null) ...<Widget>[
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(_erro!,
                                  textAlign: TextAlign.center, style: ts(13, color: const Color(0xFFFFB4AB), lineHeight: 19)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AppButton(
                      kind: ButtonKind.secondary,
                      minHeight: 50,
                      fontSize: 15,
                      onPressed: () => Navigator.of(context).pop(),
                      children: const <Widget>[Text('Cancelar')],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      minHeight: 50,
                      fontSize: 15,
                      onPressed: imagem == null || _gerando ? null : _confirmar,
                      children: <Widget>[
                        if (_gerando) const Spinner(color: AppColors.white),
                        Text(_gerando ? 'Recortando…' : 'Usar esta foto'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _carregando(double lado) {
    return SizedBox(
      width: lado,
      height: lado,
      child: Center(
        child: _erro == null
            ? const Spinner(size: 30, color: AppColors.white)
            : const AppIcon('alert', size: 32, color: Color(0xFFB6C4CB)),
      ),
    );
  }

  Widget _area(Size imagem, double lado) {
    _preparar(lado);
    return SizedBox(
      width: lado,
      height: lado,
      child: Stack(
        children: <Widget>[
          // Só o que está dentro desta caixa vai para a foto recortada.
          Fotografia(child: RepaintBoundary(
            key: _chaveRecorte,
            child: ClipRect(
              child: InteractiveViewer(
                transformationController: _transformacao,
                constrained: false,
                minScale: 1,
                maxScale: _zoomMaximo,
                boundaryMargin: EdgeInsets.zero,
                onInteractionUpdate: (_) {
                  final z = _transformacao.value.getMaxScaleOnAxis().clamp(1.0, _zoomMaximo).toDouble();
                  if ((z - _zoom).abs() > 0.01) setState(() => _zoom = z);
                },
                child: SizedBox(
                  width: _filho.width,
                  height: _filho.height,
                  child: Image.memory(
                    widget.bytes,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
          )),
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _MascaraCircular())),
          ),
        ],
      ),
    );
  }

  Widget _controleDeZoom(double lado) {
    return SizedBox(
      width: lado,
      child: Row(
        children: <Widget>[
          const AppIcon('search', size: 18, color: Color(0xFFB6C4CB)),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: AppColors.amber,
                inactiveTrackColor: const Color(0xFF34454E),
                thumbColor: AppColors.amber,
                overlayColor: const Color(0x33F2B705),
              ),
              child: Slider(
                value: _zoom,
                min: 1,
                max: _zoomMaximo,
                semanticFormatterCallback: (v) => 'Zoom ${v.toStringAsFixed(1)} vezes',
                onChanged: _aplicarZoom,
              ),
            ),
          ),
          Text('${_zoom.toStringAsFixed(1)}×', style: ts(12, color: const Color(0xFFB6C4CB))),
        ],
      ),
    );
  }
}

/// Escurece o que fica fora do círculo e desenha a borda dele.
class _MascaraCircular extends CustomPainter {
  const _MascaraCircular();

  @override
  void paint(Canvas canvas, Size size) {
    final caixa = Offset.zero & size;
    final fora = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(caixa)
      ..addOval(caixa);
    canvas.drawPath(fora, Paint()..color = const Color(0xAA0B1317));
    canvas.drawOval(
      caixa.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xCCFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_MascaraCircular oldDelegate) => false;
}
