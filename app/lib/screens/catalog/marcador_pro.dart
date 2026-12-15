import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

import '../../data/models.dart';

/// Um profissional no mapa: onde fica e como o pin dele é desenhado.
class MarcadorPro {
  const MarcadorPro({required this.id, required this.ponto, required this.iniciais, this.fotoUrl});

  final String id;
  final Ponto ponto;
  final String iniciais;

  /// Foto de perfil. Sem ela, o pin mostra as iniciais.
  final String? fotoUrl;
}

/// Fotos já baixadas (por endereço), para não baixar de novo a cada redesenho.
final Map<String, Uint8List?> _fotosBaixadas = <String, Uint8List?>{};

/// Baixa a foto do profissional. Nulo se falhar ou demorar: o pin cai nas iniciais.
Future<Uint8List?> baixarFoto(String url) async {
  if (_fotosBaixadas.containsKey(url)) return _fotosBaixadas[url];
  Uint8List? bytes;
  try {
    final resposta = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
    if (resposta.statusCode == 200 && resposta.bodyBytes.isNotEmpty) bytes = resposta.bodyBytes;
  } catch (_) {
    bytes = null;
  }
  _fotosBaixadas[url] = bytes;
  return bytes;
}

/// Tamanho do desenho, em pixels. É mostrado em metade disso (pixelRatio 2).
const double kTamanhoMarcador = 112;

/// Desenha o pin redondo do profissional: a foto (ou as iniciais) dentro de um
/// anel branco com sombra. Com [ativo], o anel é amarelo e um pouco maior.
Future<Uint8List> desenharMarcador({required String iniciais, Uint8List? foto, bool ativo = false}) async {
  const centro = kTamanhoMarcador / 2;
  final gravador = ui.PictureRecorder();
  final tela = Canvas(gravador, const Rect.fromLTWH(0, 0, kTamanhoMarcador, kTamanhoMarcador));

  final raioAnel = ativo ? 51.0 : 46.0;
  tela.drawCircle(
    const Offset(centro, centro + 3),
    raioAnel,
    Paint()
      ..color = const Color(0x40000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  if (ativo) {
    tela.drawCircle(const Offset(centro, centro), raioAnel, Paint()..color = const Color(0xFFF2B705));
    tela.drawCircle(const Offset(centro, centro), 46.5, Paint()..color = const Color(0xFFFFFFFF));
  } else {
    tela.drawCircle(const Offset(centro, centro), raioAnel, Paint()..color = const Color(0xFFFFFFFF));
  }

  const raioMiolo = 40.0;
  const miolo = Rect.fromLTWH(centro - raioMiolo, centro - raioMiolo, raioMiolo * 2, raioMiolo * 2);
  var desenhouFoto = false;
  if (foto != null) {
    try {
      final codec = await ui.instantiateImageCodec(foto);
      final quadro = await codec.getNextFrame();
      final imagem = quadro.image;
      final lado = imagem.width < imagem.height ? imagem.width : imagem.height;
      final origem = Rect.fromLTWH((imagem.width - lado) / 2, (imagem.height - lado) / 2, lado.toDouble(), lado.toDouble());
      tela.save();
      tela.clipPath(Path()..addOval(miolo));
      tela.drawImageRect(imagem, origem, miolo, Paint()..filterQuality = FilterQuality.high);
      tela.restore();
      desenhouFoto = true;
    } catch (_) {
      desenhouFoto = false;
    }
  }
  if (!desenhouFoto) {
    tela.drawCircle(const Offset(centro, centro), raioMiolo, Paint()..color = const Color(0xFF0F5F73));
    final texto = TextPainter(
      text: TextSpan(
        text: iniciais,
        style: const TextStyle(fontFamily: 'Inter', fontSize: 33, fontWeight: FontWeight.w700, color: Color(0xFFFFFFFF)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    texto.paint(tela, Offset(centro - texto.width / 2, centro - texto.height / 2));
  }

  final imagem = await gravador.endRecording().toImage(kTamanhoMarcador.toInt(), kTamanhoMarcador.toInt());
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  return dados!.buffer.asUint8List();
}
