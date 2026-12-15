import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/catalog_data.dart';
import '../../theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';

double _deg(double degrees) => degrees * math.pi / 180;

/// Pino "você está aqui" com sombra.
class UserPin extends StatelessWidget {
  const UserPin({super.key, this.size = 31});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 0,
            top: 2,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 1, sigmaY: 1),
              child: RawSvgIcon(kUserPinShadowSvg, size: size),
            ),
          ),
          RawSvgIcon(kUserPinSvg, size: size),
        ],
      ),
    );
  }
}

/// Mapa ilustrativo de Acopiara (MapArt do ReparaApp.tsx): quarteirões dos bairros,
/// açude, duas ruas, os profissionais e o pino de localização.
class MapArt extends StatefulWidget {
  const MapArt({
    super.key,
    this.interactive = false,
    this.pin = false,
    this.active = '1',
    this.onPoint,
    this.onPro,
  });

  final bool interactive;
  final bool pin;
  final String active;
  final VoidCallback? onPoint;
  final ValueChanged<String>? onPro;

  @override
  State<MapArt> createState() => _MapArtState();
}

class _MapArtState extends State<MapArt> {
  static const List<double> _dotX = <double>[44, 65, 29, 72, 20, 52];
  static const List<double> _dotY = <double>[40, 59, 68, 25, 30, 80];
  static const List<Color> _blockColors = <Color>[
    Color(0xFFDCEEF0),
    Color(0xFFE3F1F4),
    Color(0xFFE6EEF7),
    Color(0xFFEAF3EE),
    Color(0xFFE6EEF7),
    Color(0xFFDCEEF0),
    Color(0xFFE3F1F4),
    Color(0xFFEAF3EE),
  ];

  double _zoom = 1;
  Offset _point = const Offset(50, 52);
  double _pinchStart = 1;

  void _setZoom(double value) => setState(() => _zoom = value.clamp(1.0, 2.5).toDouble());

  void _tap(Offset local, double width, double height) {
    setState(() {
      _point = Offset(
        50 + ((local.dx / width) * 100 - 50) / _zoom,
        50 + ((local.dy / height) * 100 - 50) / _zoom,
      );
    });
    widget.onPoint?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final drawing = ClipRect(
          child: ColoredBox(
            color: const Color(0xFFEEF4F6),
            child: AnimatedScale(
              scale: _zoom,
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(clipBehavior: Clip.none, children: _layers(width, height)),
              ),
            ),
          ),
        );
        if (!widget.interactive) return drawing;
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: Semantics(
                label: 'Toque para marcar sua localização no mapa ilustrativo',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => _tap(details.localPosition, width, height),
                  onScaleStart: (_) => _pinchStart = _zoom,
                  onScaleUpdate: (details) {
                    if (details.pointerCount >= 2) _setZoom(_pinchStart * details.scale);
                  },
                  child: drawing,
                ),
              ),
            ),
            Positioned(right: 12, top: 66, child: _zoomControls()),
          ],
        );
      },
    );
  }

  List<Widget> _layers(double w, double h) {
    final gap = widget.interactive ? 18.0 : 10.0;
    final roadHeight = widget.interactive ? 24.0 : 16.0;
    final dotSize = widget.interactive ? 35.0 : 28.0;
    return <Widget>[
      Positioned(
        left: -20,
        top: -20,
        width: w + 40,
        height: h + 40,
        child: Transform.rotate(angle: _deg(-12), child: _grid(gap)),
      ),
      Positioned(
        right: -0.17 * w,
        bottom: -0.07 * h,
        width: 0.37 * w,
        height: 0.56 * h,
        child: Transform.rotate(angle: _deg(20), child: _lake(0.37 * w, 0.56 * h)),
      ),
      _road('Av. Paulino Félix', w, top: 0.53 * h, angle: -12, height: roadHeight),
      _road('Rua Dr. Tibúrcio', w, top: 0.37 * h, angle: 78, height: roadHeight),
      if (widget.pin)
        Positioned(
          left: _point.dx / 100 * w - 115,
          top: _point.dy / 100 * h - 115,
          width: 230,
          height: 230,
          child: const CustomPaint(
            painter: DashedCirclePainter(color: AppColors.teal, fill: Color(0x190E7C6B)),
          ),
        ),
      for (var i = 0; i < kDemoPros.length && i < _dotX.length; i++) _dot(i, w, h, dotSize),
      if (!widget.interactive || widget.pin)
        Positioned(
          left: _point.dx / 100 * w,
          top: _point.dy / 100 * h,
          child: const FractionalTranslation(translation: Offset(-0.5, -0.8), child: UserPin()),
        ),
    ];
  }

  Widget _grid(double gap) {
    Widget cell(int index) => index < kBairros.length ? _block(index) : const SizedBox.shrink();
    Widget row(int r) => Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 10, child: cell(r * 3)),
              SizedBox(width: gap),
              Expanded(flex: 11, child: cell(r * 3 + 1)),
              SizedBox(width: gap),
              Expanded(flex: 10, child: cell(r * 3 + 2)),
            ],
          ),
        );
    return Column(
      children: <Widget>[row(0), SizedBox(height: gap), row(1), SizedBox(height: gap), row(2)],
    );
  }

  Widget _block(int index) {
    return Container(
      decoration: BoxDecoration(
        color: _blockColors[index],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.white, width: 3),
      ),
      padding: EdgeInsets.all(widget.interactive ? 6 : 14),
      alignment: Alignment.center,
      child: OverflowBox(
        minHeight: 0,
        maxHeight: double.infinity,
        child: Transform.rotate(
          angle: _deg(12),
          child: Text(
            kBairros[index],
            textAlign: TextAlign.center,
            style: ts(11, weight: FontWeight.w500, color: const Color(0xFF66898E)),
          ),
        ),
      ),
    );
  }

  Widget _lake(double lw, double lh) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFBFE3EE),
        borderRadius: BorderRadius.only(
          topLeft: Radius.elliptical(0.43 * lw, 0.52 * lh),
          topRight: Radius.elliptical(0.57 * lw, 0.36 * lh),
          bottomRight: Radius.elliptical(0.63 * lw, 0.64 * lh),
          bottomLeft: Radius.elliptical(0.37 * lw, 0.48 * lh),
        ),
      ),
      alignment: Alignment.center,
      child: Padding(
        padding: EdgeInsets.only(right: 0.2 * lw),
        child: Transform.rotate(
          angle: _deg(-20),
          child: Text(
            'Açude de\nAcopiara',
            textAlign: TextAlign.center,
            style: ts(11, color: const Color(0xFF5D929E)),
          ),
        ),
      ),
    );
  }

  Widget _road(String label, double w, {required double top, required double angle, required double height}) {
    return Positioned(
      left: -0.1 * w,
      top: top,
      width: 1.2 * w,
      height: height,
      child: Transform.rotate(
        angle: _deg(angle),
        child: Container(
          color: AppColors.white,
          alignment: Alignment.topCenter,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: ts(11, color: const Color(0xFF7D979F), letterSpacing: 0.8, lineHeight: 14),
          ),
        ),
      ),
    );
  }

  Widget _dot(int index, double w, double h, double size) {
    final pro = kDemoPros[index];
    final selected = widget.active == pro.id;
    final color = (selected || index.isOdd) ? AppColors.teal : AppColors.brand;
    Widget dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: AppColors.white, width: 3),
        boxShadow: <BoxShadow>[
          if (selected) const BoxShadow(color: Color(0x160E7C6B), spreadRadius: 6),
          const BoxShadow(color: Color(0x180F1F2A), offset: Offset(0, 2), blurRadius: 4),
        ],
      ),
      alignment: Alignment.center,
      child: AppIcon(iconForArea(pro.area), size: 15, color: AppColors.white),
    );
    if (selected) dot = Transform.scale(scale: 1.15, child: dot);
    if (widget.interactive) {
      dot = Semantics(
        button: true,
        label: pro.name,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onPro?.call(pro.id),
          child: dot,
        ),
      );
    }
    return Positioned(left: _dotX[index] / 100 * w, top: _dotY[index] / 100 * h, child: dot);
  }

  Widget _zoomControls() {
    Widget button(String label, String semantics, bool enabled, VoidCallback onTap) {
      return Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Pressable(
          onTap: enabled ? onTap : null,
          semanticsLabel: semantics,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(child: Text(label, style: ts(23, color: AppColors.brand))),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x0A0F1F2A), offset: Offset(0, 3), blurRadius: 12)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          button('+', 'Aumentar zoom', _zoom < 2.5, () => _setZoom(_zoom + 0.25)),
          Text('${_zoom.toStringAsFixed(1)}×', style: ts(11, color: AppColors.brand)),
          button('−', 'Diminuir zoom', _zoom > 1, () => _setZoom(_zoom - 0.25)),
        ],
      ),
    );
  }
}
