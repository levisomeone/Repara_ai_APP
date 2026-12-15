import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../data/catalog_data.dart';
import '../../data/models.dart';
import 'marcador_pro.dart';

/// Mapa de ruas de graça: tiles do OpenFreeMap, sem chave de API nem cadastro.
const String kEstiloMapa = 'https://tiles.openfreemap.org/styles/liberty';

/// Mapa real com os profissionais, o cliente e o círculo do raio escolhido.
///
/// Cada profissional é um pin redondo com a foto de perfil (ou as iniciais).
/// Os pins entram com uma animação, o escolhido cresce e tocar num deles abre o perfil.
class MapaReal extends StatefulWidget {
  const MapaReal({
    super.key,
    required this.marcadores,
    required this.usuario,
    required this.raioKm,
    required this.ativo,
    required this.onToque,
    required this.onPro,
  });

  /// Só os profissionais que devem aparecer agora.
  final List<MarcadorPro> marcadores;
  final Ponto? usuario;
  final double raioKm;
  final String ativo;
  final ValueChanged<Ponto> onToque;

  /// Chamado com o id do profissional tocado.
  final ValueChanged<String> onPro;

  @override
  State<MapaReal> createState() => _MapaRealState();
}

class _MapaRealState extends State<MapaReal> {
  static const String _fonte = 'pros-fonte';
  static const String _camada = 'pros-camada';
  static const String _camadaAtiva = 'pros-camada-ativa';
  static const double _tamanho = 0.85; // pin normal
  static const double _tamanhoAtivo = 1.12; // pin escolhido

  MapLibreMapController? _mapa;
  bool _pronto = false;
  bool _desenhando = false;
  bool _desenharDeNovo = false;

  // Pin azul da pessoa: um círculo de "pulso" que cresce e some, em repetição.
  Circle? _halo;
  Timer? _pulso;
  bool _pulsando = false;
  double _fase = 0;

  // Pins dos profissionais.
  final Set<String> _imagens = <String>{};
  List<String> _idsPorIndice = <String>[];
  bool _camadasCriadas = false;
  bool _sincronizando = false;
  bool _sincronizarDeNovo = false;
  int _versaoAnimacao = 0;
  String _ativoNoMapa = '';

  @override
  void didUpdateWidget(MapaReal antigo) {
    super.didUpdateWidget(antigo);
    final mudouUsuario =
        antigo.usuario?.latitude != widget.usuario?.latitude || antigo.usuario?.longitude != widget.usuario?.longitude;
    if (mudouUsuario || antigo.raioKm != widget.raioKm) {
      _desenhar();
      _mover();
    }
    final idsAntes = antigo.marcadores.map((m) => m.id).toSet();
    final idsAgora = widget.marcadores.map((m) => m.id).toSet();
    if (!setEquals(idsAntes, idsAgora)) {
      _sincronizar();
    } else if (antigo.ativo != widget.ativo) {
      _animarAtivo();
    }
  }

  @override
  void dispose() {
    _versaoAnimacao++;
    _pulso?.cancel();
    _mapa?.onFeatureTapped.remove(_tocouFeature);
    super.dispose();
  }

  void _tocouFeature(math.Point<double> ponto, LatLng coordenadas, String id, String camada, Annotation? anotacao) {
    if (camada != _camada && camada != _camadaAtiva) return;
    final indice = int.tryParse(id);
    if (indice == null || indice < 0 || indice >= _idsPorIndice.length) return;
    widget.onPro(_idsPorIndice[indice]);
  }

  double get _zoom {
    if (widget.usuario == null) return 14;
    final raio = widget.raioKm;
    // MapLibre usa tiles de 512 px: nestes zooms o círculo do raio cabe inteiro
    // na área do mapa (345 px de altura).
    if (raio == 0) return 14.2;
    if (raio <= 0.3) return 15.2;
    if (raio <= 1) return 13.6;
    if (raio <= 2) return 12.6;
    return 11.4;
  }

  LatLng get _centro {
    final p = widget.usuario ?? kCentroAcopiara;
    return LatLng(p.latitude, p.longitude);
  }

  void _mover() {
    if (!_pronto) return;
    _mapa?.animateCamera(
      CameraUpdate.newLatLngZoom(_centro, _zoom),
      duration: const Duration(milliseconds: 700),
    );
  }

  List<LatLng> _circulo(Ponto centro, double metros) {
    return <LatLng>[
      for (var i = 0; i <= 64; i++)
        LatLng(
          centro.latitude + (math.sin(i / 64 * 2 * math.pi) * metros) / 111320,
          centro.longitude + (math.cos(i / 64 * 2 * math.pi) * metros) / (111320 * math.cos(centro.latitude * math.pi / 180)),
        ),
    ];
  }

  /// Redesenha o raio e o pin azul da pessoa. Se algo mudar no meio, desenha de novo.
  Future<void> _desenhar() async {
    final mapa = _mapa;
    if (mapa == null || !_pronto) return;
    if (_desenhando) {
      _desenharDeNovo = true;
      return;
    }
    _desenhando = true;
    try {
      do {
        _desenharDeNovo = false;
        _halo = null;
        await mapa.clearFills();
        await mapa.clearCircles();
        final usuario = widget.usuario;
        if (usuario != null && widget.raioKm > 0) {
          await mapa.addFill(FillOptions(
            geometry: <List<LatLng>>[_circulo(usuario, widget.raioKm * 1000)],
            fillColor: '#0e7c6b',
            fillOpacity: 0.14,
            fillOutlineColor: '#0e7c6b',
          ));
        }
        if (usuario != null) {
          final posicao = LatLng(usuario.latitude, usuario.longitude);
          _halo = await mapa.addCircle(CircleOptions(
            geometry: posicao,
            circleRadius: 9,
            circleColor: '#2563eb',
            circleOpacity: 0.4,
          ));
          await mapa.addCircle(CircleOptions(
            geometry: posicao,
            circleRadius: 8,
            circleColor: '#2563eb',
            circleStrokeColor: '#ffffff',
            circleStrokeWidth: 3,
          ));
        }
      } while (_desenharDeNovo && mounted);
    } catch (error) {
      debugPrint('Falha ao desenhar o mapa: $error');
    } finally {
      _desenhando = false;
    }
    _ajustarPulso();
  }

  /// Liga o pulso só quando há um pin azul na tela.
  void _ajustarPulso() {
    if (_halo == null || !mounted) {
      _pulso?.cancel();
      _pulso = null;
      return;
    }
    _pulso ??= Timer.periodic(const Duration(milliseconds: 80), (_) => _passoDoPulso());
  }

  Future<void> _passoDoPulso() async {
    final halo = _halo;
    final mapa = _mapa;
    if (halo == null || mapa == null || _desenhando || _pulsando || !mounted) return;
    _pulsando = true;
    try {
      _fase = (_fase + 0.05) % 1;
      final t = Curves.easeOut.transform(_fase);
      await mapa.updateCircle(
        halo,
        CircleOptions(circleRadius: 9 + 24 * t, circleOpacity: 0.45 * (1 - t)),
      );
    } catch (_) {
      // O círculo foi trocado no meio do passo; o próximo desenho recria o pulso.
      _halo = null;
    } finally {
      _pulsando = false;
    }
  }

  // ------------------------------------------------------------ Pins com foto

  SymbolLayerProperties _estilo({required String imagem, required double tamanho, required double opacidade}) {
    return SymbolLayerProperties(
      iconImage: <dynamic>['get', imagem],
      iconSize: tamanho,
      iconOpacity: opacidade,
      iconAllowOverlap: true,
      iconIgnorePlacement: true,
      iconAnchor: 'center',
    );
  }

  /// Roda [passo] de 0 a 1 em [ms] milissegundos, no ritmo do mapa. Para se outra
  /// animação começar ([versao] mudou).
  Future<void> _animar(int ms, Curve curva, int versao, Future<void> Function(double t) passo) async {
    final relogio = Stopwatch()..start();
    while (mounted && versao == _versaoAnimacao) {
      final t = (relogio.elapsedMilliseconds / ms).clamp(0.0, 1.0);
      await passo(curva.transform(t));
      if (t >= 1) return;
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  }

  Future<void> _garantirImagens(MapLibreMapController mapa, List<MarcadorPro> marcadores) async {
    await Future.wait(<Future<void>>[
      for (final m in marcadores)
        if (!_imagens.contains(m.id))
          () async {
            final foto = m.fotoUrl == null || m.fotoUrl!.isEmpty ? null : await baixarFoto(m.fotoUrl!);
            final normal = await desenharMarcador(iniciais: m.iniciais, foto: foto);
            final ativo = await desenharMarcador(iniciais: m.iniciais, foto: foto, ativo: true);
            await mapa.addImage('pro-${m.id}', normal, false, 2);
            await mapa.addImage('pro-${m.id}-ativo', ativo, false, 2);
            _imagens.add(m.id);
          }(),
    ]);
  }

  /// Põe os pins dos profissionais no mapa e os faz aparecer crescendo.
  Future<void> _sincronizar() async {
    final mapa = _mapa;
    if (mapa == null || !_pronto) return;
    if (_sincronizando) {
      _sincronizarDeNovo = true;
      return;
    }
    _sincronizando = true;
    try {
      do {
        _sincronizarDeNovo = false;
        final marcadores = widget.marcadores;
        await _garantirImagens(mapa, marcadores);
        if (!mounted) return;
        _idsPorIndice = <String>[for (final m in marcadores) m.id];
        final dados = <String, dynamic>{
          'type': 'FeatureCollection',
          'features': <Map<String, dynamic>>[
            for (var i = 0; i < marcadores.length; i++)
              <String, dynamic>{
                'type': 'Feature',
                'id': i,
                'geometry': <String, dynamic>{
                  'type': 'Point',
                  'coordinates': <double>[marcadores[i].ponto.longitude, marcadores[i].ponto.latitude],
                },
                'properties': <String, dynamic>{
                  'pid': marcadores[i].id,
                  'img': 'pro-${marcadores[i].id}',
                  'imgAtivo': 'pro-${marcadores[i].id}-ativo',
                },
              },
          ],
        };
        final versao = ++_versaoAnimacao;
        if (!_camadasCriadas) {
          await mapa.addGeoJsonSource(_fonte, dados);
          await mapa.addSymbolLayer(_fonte, _camada, _estilo(imagem: 'img', tamanho: 0.1, opacidade: 0));
          await mapa.addSymbolLayer(
            _fonte,
            _camadaAtiva,
            _estilo(imagem: 'imgAtivo', tamanho: _tamanhoAtivo, opacidade: 1),
            filter: <dynamic>[
              '==',
              <dynamic>['get', 'pid'],
              widget.ativo
            ],
          );
          _camadasCriadas = true;
        } else {
          await mapa.setLayerProperties(_camada, _estilo(imagem: 'img', tamanho: 0.1, opacidade: 0));
          await mapa.setGeoJsonSource(_fonte, dados);
        }
        _ativoNoMapa = widget.ativo;
        await mapa.setLayerFilter(_camadaAtiva, <dynamic>[
          '==',
          <dynamic>['get', 'pid'],
          _ativoNoMapa
        ]);
        // Entrada: os pins crescem e aparecem, com um pequeno "pulo" no fim.
        await _animar(480, Curves.easeOutBack, versao, (t) async {
          await mapa.setLayerProperties(
            _camada,
            _estilo(imagem: 'img', tamanho: 0.1 + (_tamanho - 0.1) * t, opacidade: t.clamp(0.0, 1.0)),
          );
        });
      } while (_sincronizarDeNovo && mounted);
    } catch (error) {
      debugPrint('Falha ao desenhar os pins: $error');
    } finally {
      _sincronizando = false;
    }
  }

  /// O pin escolhido cresce com um "pulo"; o anterior volta ao tamanho normal.
  Future<void> _animarAtivo() async {
    final mapa = _mapa;
    if (mapa == null || !_pronto || !_camadasCriadas || _sincronizando) return;
    final versao = ++_versaoAnimacao;
    final novo = widget.ativo;
    try {
      if (_ativoNoMapa.isNotEmpty) {
        await _animar(140, Curves.easeIn, versao, (t) async {
          await mapa.setLayerProperties(
            _camadaAtiva,
            _estilo(imagem: 'imgAtivo', tamanho: _tamanhoAtivo - (_tamanhoAtivo - _tamanho) * t, opacidade: 1),
          );
        });
      }
      if (versao != _versaoAnimacao) return;
      _ativoNoMapa = novo;
      await mapa.setLayerFilter(_camadaAtiva, <dynamic>[
        '==',
        <dynamic>['get', 'pid'],
        novo
      ]);
      if (novo.isEmpty) return;
      await _animar(320, Curves.easeOutBack, versao, (t) async {
        await mapa.setLayerProperties(
          _camadaAtiva,
          _estilo(imagem: 'imgAtivo', tamanho: _tamanho + (_tamanhoAtivo - _tamanho) * t, opacidade: 1),
        );
      });
    } catch (error) {
      debugPrint('Falha ao animar o pin escolhido: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MapLibreMap(
      styleString: kEstiloMapa,
      initialCameraPosition: CameraPosition(target: _centro, zoom: _zoom),
      compassEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      // O raio fica por baixo dos pins e não rouba o toque.
      annotationOrder: const <AnnotationType>[AnnotationType.fill, AnnotationType.circle],
      // O mapa fica dentro de uma tela que rola: os gestos são dele.
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
      onMapCreated: (controller) {
        _mapa = controller;
        controller.onFeatureTapped.add(_tocouFeature);
      },
      onStyleLoadedCallback: () {
        _pronto = true;
        _desenhar();
        _sincronizar();
        _mover();
      },
      onMapClick: (ponto, latLng) => widget.onToque(Ponto(latLng.latitude, latLng.longitude)),
    );
  }
}

/// Recorte pequeno do mapa real, parado, com o pin do profissional no meio.
/// Usado na seção "Área de atuação" do perfil. A posição é aproximada.
class MiniMapaPro extends StatefulWidget {
  const MiniMapaPro({super.key, required this.ponto});
  final Ponto ponto;

  @override
  State<MiniMapaPro> createState() => _MiniMapaProState();
}

class _MiniMapaProState extends State<MiniMapaPro> {
  MapLibreMapController? _mapa;
  bool _pronto = false;

  LatLng get _centro => LatLng(widget.ponto.latitude, widget.ponto.longitude);

  @override
  void didUpdateWidget(MiniMapaPro antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.ponto.latitude != widget.ponto.latitude || antigo.ponto.longitude != widget.ponto.longitude) {
      _mapa?.moveCamera(CameraUpdate.newLatLngZoom(_centro, 15.3));
      _desenhar();
    }
  }

  Future<void> _desenhar() async {
    final mapa = _mapa;
    if (mapa == null || !_pronto) return;
    try {
      await mapa.clearFills();
      await mapa.clearCircles();
      // A posição é aproximada: um raio suave de 150 m em volta do pin.
      final raio = <LatLng>[
        for (var i = 0; i <= 48; i++)
          LatLng(
            _centro.latitude + (math.sin(i / 48 * 2 * math.pi) * 150) / 111320,
            _centro.longitude + (math.cos(i / 48 * 2 * math.pi) * 150) / (111320 * math.cos(_centro.latitude * math.pi / 180)),
          ),
      ];
      await mapa.addFill(FillOptions(
        geometry: <List<LatLng>>[raio],
        fillColor: '#0e7c6b',
        fillOpacity: 0.16,
        fillOutlineColor: '#0e7c6b',
      ));
      await mapa.addCircle(CircleOptions(
        geometry: _centro,
        circleRadius: 11,
        circleColor: '#f2b705',
        circleStrokeColor: '#ffffff',
        circleStrokeWidth: 3,
      ));
    } catch (error) {
      debugPrint('Falha ao desenhar o recorte do mapa: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MapLibreMap(
      styleString: kEstiloMapa,
      initialCameraPosition: CameraPosition(target: _centro, zoom: 15.3),
      compassEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      scrollGesturesEnabled: false,
      zoomGesturesEnabled: false,
      onMapCreated: (controller) => _mapa = controller,
      onStyleLoadedCallback: () {
        _pronto = true;
        _desenhar();
      },
    );
  }
}
