/// Perfil profissional do prestador (o que ele preenche no app).
class ProviderProfile {
  ProviderProfile({
    required this.nomeCompleto,
    required this.area,
    required this.endereco,
    this.bairroBase = '',
    this.sobre = '',
    this.avatarPath,
    this.consentimentoLgpd = true,
    this.situacao = 'rascunho',
    this.whatsapp = '',
    this.profissao = '',
    this.servicos = const <String>[],
    this.atende = const <String>[],
    this.bairrosAtendidos = const <String>[],
    this.mostrarNoMapa = false,
    this.latitude,
    this.longitude,
    this.motivoRejeicao,
    required this.createdAt,
    required this.updatedAt,
  });

  String nomeCompleto;

  /// Nome da categoria ("Elétrica", "Reparos"...).
  String area;
  String endereco;
  String bairroBase;
  String sobre;

  /// No servidor, o caminho no bucket "avatares"; na demonstração, o arquivo local.
  String? avatarPath;
  bool consentimentoLgpd;

  /// 'rascunho' (demonstração) ou PENDENTE, APROVADO, REJEITADO, INATIVO.
  String situacao;

  /// Com DDD, só dígitos, sem o 55 do país.
  String whatsapp;
  String profissao;
  List<String> servicos;

  /// Onde o prestador trabalha: "Casas", "Comércios" e/ou "Zona rural".
  List<String> atende;

  /// Bairros, distritos e sítios que ele atende (até 20).
  List<String> bairrosAtendidos;
  bool mostrarNoMapa;
  double? latitude;
  double? longitude;
  String? motivoRejeicao;
  String createdAt;
  String updatedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'nomeCompleto': nomeCompleto,
        'area': area,
        'endereco': endereco,
        'bairroBase': bairroBase,
        'sobre': sobre,
        'avatarPath': avatarPath,
        'consentimentoLgpd': consentimentoLgpd,
        'situacao': situacao,
        'whatsapp': whatsapp,
        'profissao': profissao,
        'servicos': servicos,
        'atende': atende,
        'bairrosAtendidos': bairrosAtendidos,
        'mostrarNoMapa': mostrarNoMapa,
        'latitude': latitude,
        'longitude': longitude,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory ProviderProfile.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toIso8601String();
    return ProviderProfile(
      nomeCompleto: json['nomeCompleto'] as String? ?? '',
      area: json['area'] as String? ?? '',
      endereco: json['endereco'] as String? ?? '',
      bairroBase: json['bairroBase'] as String? ?? '',
      sobre: json['sobre'] as String? ?? '',
      avatarPath: json['avatarPath'] as String?,
      consentimentoLgpd: json['consentimentoLgpd'] as bool? ?? false,
      situacao: json['situacao'] as String? ?? 'rascunho',
      whatsapp: json['whatsapp'] as String? ?? '',
      profissao: json['profissao'] as String? ?? '',
      servicos: (json['servicos'] as List<dynamic>?)?.whereType<String>().toList() ?? const <String>[],
      atende: (json['atende'] as List<dynamic>?)?.whereType<String>().toList() ?? const <String>[],
      bairrosAtendidos: (json['bairrosAtendidos'] as List<dynamic>?)?.whereType<String>().toList() ?? const <String>[],
      mostrarNoMapa: json['mostrarNoMapa'] as bool? ?? false,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      createdAt: json['createdAt'] as String? ?? now,
      updatedAt: json['updatedAt'] as String? ?? now,
    );
  }
}
