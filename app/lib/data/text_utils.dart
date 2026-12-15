// Funções de texto do Make: normalização de busca, CPF/CNPJ e endereço.

import 'dart:math' as math;

import 'models.dart';

const Map<String, String> _semAcento = <String, String>{
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'ñ': 'n',
};

/// Minúsculas e sem acentos (igual ao `normalize` do ReparaApp.tsx).
String normalize(String value) {
  final buffer = StringBuffer();
  for (final rune in value.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_semAcento[ch] ?? ch);
  }
  return buffer.toString();
}

/// 0.5 → "0,5" (toLocaleString pt-BR).
String formatKm(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toString().replaceAll('.', ',');
}

String firstName(String name) => name.split(' ').first;

/// Iniciais: "Marcos Lima" → "ML".
String initialsOf(String name, {bool upper = true}) {
  final letters = name.split(' ').where((w) => w.isNotEmpty).map((w) => w[0]).take(2).join();
  return upper ? letters.toUpperCase() : letters;
}

/// Ordenação estável (como o sort do JavaScript).
List<T> stableSorted<T>(List<T> items, int Function(T a, T b) compare) {
  final order = List<int>.generate(items.length, (i) => i);
  order.sort((x, y) {
    final c = compare(items[x], items[y]);
    return c != 0 ? c : x - y;
  });
  return <T>[for (final i in order) items[i]];
}

String onlyDigits(String value) => value.replaceAll(RegExp(r'\D'), '');

/// Máscara de CPF (000.000.000-00) ou CNPJ (00.000.000/0000-00) enquanto digita.
String formatCpfCnpj(String value) {
  var d = onlyDigits(value);
  if (d.length > 14) d = d.substring(0, 14);
  if (d.length <= 11) {
    d = d.replaceFirstMapped(RegExp(r'^(\d{3})(\d)'), (m) => '${m[1]}.${m[2]}');
    d = d.replaceFirstMapped(RegExp(r'^(\d{3})\.(\d{3})(\d)'), (m) => '${m[1]}.${m[2]}.${m[3]}');
    d = d.replaceFirstMapped(RegExp(r'\.(\d{3})(\d)'), (m) => '.${m[1]}-${m[2]}');
    return d;
  }
  d = d.replaceFirstMapped(RegExp(r'^(\d{2})(\d)'), (m) => '${m[1]}.${m[2]}');
  d = d.replaceFirstMapped(RegExp(r'^(\d{2})\.(\d{3})(\d)'), (m) => '${m[1]}.${m[2]}.${m[3]}');
  d = d.replaceFirstMapped(RegExp(r'\.(\d{3})(\d)'), (m) => '.${m[1]}/${m[2]}');
  d = d.replaceFirstMapped(RegExp(r'(\d{4})(\d)'), (m) => '${m[1]}-${m[2]}');
  return d;
}

bool _allEqual(String value) => RegExp(r'^(\d)\1+$').hasMatch(value);

bool _isValidCpf(String v) {
  if (v.length != 11 || _allEqual(v)) return false;
  int digit(int length) {
    var sum = 0;
    for (var i = 0; i < length; i++) {
      sum += int.parse(v[i]) * (length + 1 - i);
    }
    final remainder = (sum * 10) % 11;
    return remainder == 10 ? 0 : remainder;
  }

  return digit(9) == int.parse(v[9]) && digit(10) == int.parse(v[10]);
}

bool _isValidCnpj(String v) {
  if (v.length != 14 || _allEqual(v)) return false;
  int calculate(String base) {
    final weights =
        base.length == 12 ? const <int>[5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2] : const <int>[6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    var sum = 0;
    for (var i = 0; i < base.length; i++) {
      sum += int.parse(base[i]) * weights[i];
    }
    final remainder = sum % 11;
    return remainder < 2 ? 0 : 11 - remainder;
  }

  final first = calculate(v.substring(0, 12));
  final second = calculate('${v.substring(0, 12)}$first');
  return v.endsWith('$first$second');
}

bool isValidCpfCnpj(String value) {
  final normalized = onlyDigits(value);
  return _isValidCpf(normalized) || _isValidCnpj(normalized);
}

/// O perfil guarda o endereço num só texto: "rua | complemento | cidade - UF".
class AddressParts {
  const AddressParts({required this.rua, required this.complemento, required this.cidade, required this.uf});
  final String rua;
  final String complemento;
  final String cidade;
  final String uf;
}

const String _sep = ' | ';

String cleanPart(String value) => value.replaceAll('|', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

AddressParts parseAddress(String? endereco) {
  final text = endereco ?? '';
  final parts = text.split(_sep);
  if (parts.length >= 3) {
    final cidadeUf = parts[2].split(' - ');
    return AddressParts(
      rua: parts[0],
      complemento: parts[1],
      cidade: cidadeUf.isNotEmpty ? cidadeUf[0] : '',
      uf: cidadeUf.length > 1 ? cidadeUf[1] : '',
    );
  }
  return AddressParts(rua: text, complemento: '', cidade: 'Acopiara', uf: 'CE');
}

String formatAddress(AddressParts a) {
  return <String>[
    cleanPart(a.rua),
    cleanPart(a.complemento),
    '${cleanPart(a.cidade)} - ${cleanPart(a.uf).toUpperCase()}',
  ].join(_sep);
}

/// Distância em linha reta (Haversine), em km.
double distanciaKm(Ponto a, Ponto b) {
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLng = rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371 * math.asin(math.min(1, math.sqrt(h)));
}

/// "0,3 km"; nulo quando não há como medir.
String? formatDistancia(double? km) {
  if (km == null) return null;
  return km < 0.1 ? 'menos de 100 m' : '${formatKm(km)} km';
}

/// WhatsApp: DDD + número, só dígitos.
bool whatsappValido(String digitos) => RegExp(r'^[1-9][0-9][0-9]{8,9}$').hasMatch(digitos);

/// "5588999998888" ou "88999998888" → "(88) 99999-8888".
String formatWhatsapp(String valor) {
  var d = onlyDigits(valor);
  if (d.length > 11 && d.startsWith('55')) d = d.substring(2);
  if (d.length < 10) return d;
  return '(${d.substring(0, 2)}) ${d.substring(2, d.length - 4)}-${d.substring(d.length - 4)}';
}
