import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repara_ai/screens/catalog/marcador_pro.dart';

/// PNG de uma cor só, retangular (como uma foto de verdade, que raramente é quadrada).
Future<Uint8List> _foto(Color cor) async {
  final gravador = ui.PictureRecorder();
  Canvas(gravador).drawRect(const Rect.fromLTWH(0, 0, 200, 120), Paint()..color = cor);
  final imagem = await gravador.endRecording().toImage(200, 120);
  return (await imagem.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

Future<Color> _pixel(Uint8List png, int x, int y) async {
  final codec = await ui.instantiateImageCodec(png);
  final imagem = (await codec.getNextFrame()).image;
  final dados = (await imagem.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final i = (y * imagem.width + x) * 4;
  return Color.fromARGB(dados.getUint8(i + 3), dados.getUint8(i), dados.getUint8(i + 1), dados.getUint8(i + 2));
}

void main() {
  testWidgets('o pin usa a foto quando existe e as iniciais quando não', (tester) async {
    await tester.runAsync(() async {
      final foto = await _foto(const Color(0xFFD32F2F));
      final comFoto = await desenharMarcador(iniciais: 'AB', foto: foto);
      final semFoto = await desenharMarcador(iniciais: 'AB');
      final fotoInvalida = await desenharMarcador(iniciais: 'AB', foto: Uint8List.fromList(<int>[1, 2, 3]));

      final meio = (kTamanhoMarcador / 2).round();
      // Foto: o miolo é do vermelho da foto; o canto é transparente (pin redondo).
      expect(await _pixel(comFoto, meio, meio), const Color(0xFFD32F2F));
      expect((await _pixel(comFoto, 1, 1)).a, 0);
      // Sem foto: o fundo do miolo é a cor da marca; foto quebrada cai nas iniciais.
      expect(await _pixel(semFoto, meio - 25, meio - 25), const Color(0xFF0F5F73));
      expect(await _pixel(fotoInvalida, meio - 25, meio - 25), const Color(0xFF0F5F73));
      // Escolhido: o anel é amarelo.
      final ativo = await desenharMarcador(iniciais: 'AB', foto: foto, ativo: true);
      expect(await _pixel(ativo, meio, meio - 49), const Color(0xFFF2B705));
    });
  });
}
