import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Os mesmos ícones do componente Icon.tsx do Make (traço de 24×24).
const Map<String, String> kIconPaths = <String, String>{
  'pin': '<path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2.5"/>',
  'search': '<circle cx="10.5" cy="10.5" r="7"/><path d="m16 16 5 5"/>',
  'filter': '<path d="M4 7h16M4 17h16"/><circle cx="9" cy="7" r="3" fill="currentColor" stroke="white"/>'
      '<circle cx="15" cy="17" r="3" fill="currentColor" stroke="white"/>',
  'zap': '<path d="m13 2-9 12h7l-1 8 10-13h-7l1-7Z"/>',
  'brick': '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9h18M3 15h18M11 4v5M8 9v6M16 9v6M12 15v5"/>',
  'wrench': '<path d="M14.5 6.5 18 3a6 6 0 0 0-7.5 7.5L3 18a2.1 2.1 0 0 0 3 3l7.5-7.5A6 6 0 0 0 21 6l-3.5 3.5Z"/>',
  'brush': '<path d="m14 3 7 7-8 8-7-7 8-8ZM8 13l-5 5 3 3 5-5M13 5l6 6"/><path d="m3 18 3 3"/>',
  'sparkles': '<path d="m12 3 2.5 6.5L21 12l-6.5 2.5L12 21l-2.5-6.5L3 12l6.5-2.5L12 3ZM20 2v4M18 4h4"/>',
  'cake': '<path d="M4 13h16v8H4zM3 16c3 3 3-3 6 0s3-3 6 0 3-3 6 0M6 13V9h12v4M9 9V6M15 9V6M12 5V2"/>',
  'palette': '<path d="M12 3a9 9 0 1 0 0 18h2a2 2 0 0 0 1-3.7 1.7 1.7 0 0 1 1-3.3h2a3 3 0 0 0 3-3c0-4.4-4-8-9-8Z"/>'
      '<path d="M7 10h.01M10 6.5h.01M15 7h.01M7.5 15h.01" stroke-width="3"/>',
  'grid': '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/>'
      '<rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  'heart': '<path d="M20.8 4.6a5.5 5.5 0 0 0-7.8 0l-1 1-1-1a5.5 5.5 0 0 0-7.8 7.8L12 21l8.8-8.6a5.5 5.5 0 0 0 0-7.8Z"/>',
  'home': '<path d="m3 10 9-8 9 8v10a1 1 0 0 1-1 1h-5v-8H9v8H4a1 1 0 0 1-1-1Z"/>',
  'map': '<path d="m3 5 6-3 6 3 6-3v17l-6 3-6-3-6 3V5ZM9 2v17M15 5v17"/>',
  'arrow': '<path d="m12 5-7 7 7 7M5 12h15"/>',
  'chevron': '<path d="m9 5 7 7-7 7"/>',
  'check': '<path d="m5 12 4 4L19 6"/>',
  'x': '<path d="m6 6 12 12M6 18 18 6"/>',
  'share': '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/>'
      '<path d="m8.5 10.5 7-4M8.5 13.5l7 4"/>',
  'copy': '<rect x="8" y="8" width="13" height="13" rx="2"/><path d="M16 8V3H3v13h5"/>',
  'info': '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7h.01"/>',
  'gps': '<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
  'whatsapp': '<path d="M21 11.5A9 9 0 0 1 7.4 19.2L2 21l1.8-5.4A9 9 0 1 1 21 11.5Z"/>'
      '<path d="M8 7c-3 4 5 12 8 8l-3-2-1 1c-2-1-3-2-3-3l1-1-2-3Z"/>',
  'download': '<path d="M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5"/>',
  'shield': '<path d="m12 2 8 4v6c0 5-8 10-8 10S4 17 4 12V6l8-4Z"/><path d="m8 11 3 3 5-5"/>',
  'pencil': '<path d="m4 16-1 5 5-1L19 9l-4-4L4 16Z"/><path d="m13 7 4 4"/>',
  'clock': '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  'eye': '<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12Z"/><circle cx="12" cy="12" r="2.5"/>',
  'camera': '<path d="M5 7h3l2-2h4l2 2h3a2 2 0 0 1 2 2v9H3V9a2 2 0 0 1 2-2Z"/><circle cx="12" cy="13" r="3"/>',
  'more': '<circle cx="5" cy="12" r="1" fill="currentColor"/><circle cx="12" cy="12" r="1" fill="currentColor"/>'
      '<circle cx="19" cy="12" r="1" fill="currentColor"/>',
  'lock': '<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/>',
  'award': '<circle cx="12" cy="8" r="5"/><path d="m8.5 12-1 9 4.5-3 4.5 3-1-9"/>',
  'pause': '<circle cx="12" cy="12" r="9"/><path d="M9 9v6M15 9v6"/>',
  'trash': '<path d="M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6"/>',
  'alert': '<path d="M12 3 2.5 20h19L12 3Z"/><path d="M12 9v5M12 17h.01"/>',
  'building': '<path d="M4 21V4h10v17M14 9h6v12M8 8h2M8 12h2M8 16h2M17 13h1M17 17h1M2 21h20"/>',
  'house': '<path d="m3 11 9-8 9 8v10h-6v-6H9v6H3V11Z"/>',
  'logout': '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
  'user': '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  // Olho riscado do botão "Ocultar senha" (tela de login).
  'eye-off': '<path d="M3 3l18 18"/><path d="M10.6 10.7a2 2 0 0 0 2.7 2.7"/>'
      '<path d="M9.9 4.2A10.8 10.8 0 0 1 12 4c5 0 9 4.5 10 8a12.7 12.7 0 0 1-2 3.8"/>'
      '<path d="M6.2 6.2A12.3 12.3 0 0 0 2 12c1 3.5 5 8 10 8a10.7 10.7 0 0 0 5.8-1.8"/>',
  // Olho do botão "Mostrar senha" (tela de login).
  'eye-login': '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
};

String svgDocument(String body, {String fill = 'none', String stroke = '#000000', double strokeWidth = 1.75}) {
  return '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" '
      'fill="$fill" stroke="$stroke" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round">'
      '$body</svg>';
}

/// Ícone de uma cor só (pinta o desenho com [color]).
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
    this.strokeWidth = 1.75,
  });

  final String name;
  final double size;
  final Color? color;
  final bool filled;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final Color tint = color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF0F1F2A);
    final String body = (kIconPaths[name] ?? '').replaceAll('currentColor', '#000000');
    return SvgPicture.string(
      svgDocument(body, fill: filled ? '#000000' : 'none', strokeWidth: strokeWidth),
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
}

/// Ícone com cores próprias (quando o desenho tem mais de uma cor).
class RawSvgIcon extends StatelessWidget {
  const RawSvgIcon(this.svg, {super.key, this.size = 24});

  final String svg;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.string(svg, width: size, height: size);
}

/// Ícone de filtro com as bolinhas contornadas de branco (botão de filtro).
final String kFilterIconSvg = svgDocument(
  '<path d="M4 7h16M4 17h16"/>'
  '<circle cx="9" cy="7" r="3" fill="#0F5F73" stroke="#FFFFFF"/>'
  '<circle cx="15" cy="17" r="3" fill="#0F5F73" stroke="#FFFFFF"/>',
  stroke: '#0F5F73',
);

/// Pino amarelo com contorno escuro (chip de localização e bairro escolhido).
final String kPinAmberSvg = svgDocument(kIconPaths['pin']!, fill: '#F2B705', stroke: '#0F1F2A');

/// Pino "você está aqui" do mapa: amarelo, contorno e miolo brancos.
const String kUserPinSvg = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
    '<path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 1 1 16 0Z" fill="#F2B705" stroke="#FFFFFF" '
    'stroke-width="1" stroke-linecap="round" stroke-linejoin="round"/>'
    '<circle cx="12" cy="10" r="2.5" fill="#FFFFFF" stroke="#FFFFFF" stroke-width="1"/></svg>';

/// Sombra do pino do mapa (drop-shadow do CSS).
const String kUserPinShadowSvg = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
    '<path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 1 1 16 0Z" fill="#0F1F2A" fill-opacity="0.13"/></svg>';
