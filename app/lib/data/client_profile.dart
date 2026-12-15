import 'dart:convert';
import 'dart:typed_data';

/// O que o cliente (quem só procura prestadores) pode guardar sobre si: nome, foto
/// e bairro. Fica só neste aparelho; não vai para o servidor nem para os prestadores.
class ClientProfile {
  const ClientProfile({this.nome = '', this.bairro = '', this.foto});

  final String nome;
  final String bairro;

  /// Foto já recortada (PNG pequeno).
  final Uint8List? foto;

  bool get vazio => nome.isEmpty && bairro.isEmpty && foto == null;

  ClientProfile copyWith({String? nome, String? bairro, Uint8List? foto, bool semFoto = false}) {
    return ClientProfile(
      nome: nome ?? this.nome,
      bairro: bairro ?? this.bairro,
      foto: semFoto ? null : (foto ?? this.foto),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'nome': nome,
        'bairro': bairro,
        'foto': foto == null ? null : base64Encode(foto!),
      };

  factory ClientProfile.fromJson(Map<String, dynamic> json) {
    Uint8List? foto;
    final texto = json['foto'];
    if (texto is String && texto.isNotEmpty) {
      try {
        foto = base64Decode(texto);
      } catch (_) {
        foto = null;
      }
    }
    return ClientProfile(
      nome: json['nome'] as String? ?? '',
      bairro: json['bairro'] as String? ?? '',
      foto: foto,
    );
  }
}
