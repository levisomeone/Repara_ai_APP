import 'documentos.dart';

/// Um profissional do catálogo (o tipo `Pro` do ReparaApp.tsx).
class Pro {
  const Pro({
    required this.id,
    required this.name,
    required this.full,
    required this.job,
    required this.area,
    required this.district,
    required this.distance,
    required this.verified,
    required this.services,
    required this.terms,
    this.photoIndex,
    this.photoUrl,
    this.headline,
    this.qualifications = const <String>[],
    this.serves = const <String>[],
    this.neighborhoods = const <String>[],
    this.about,
    this.whatsapp,
    this.mei,
    this.documentos = const <DocumentoPro>[],
  });

  /// uuid no servidor; '1' a '6' nos exemplos da demonstração.
  final String id;
  final String name;
  final String full;
  final String job;
  final String area;
  final String district;

  /// Em km. Nulo quando não se sabe onde o cliente (ou o profissional) está.
  final double? distance;
  final bool verified;
  final List<String> services;
  final String terms;

  /// Posição da foto dentro de `profissionais.png` (3 colunas × 2 linhas).
  final int? photoIndex;

  /// Foto vinda de um endereço (perfis publicados no servidor).
  final String? photoUrl;
  final String? headline;
  final List<String> qualifications;
  final List<String> serves;
  final List<String> neighborhoods;
  final String? about;
  final String? whatsapp;
  final bool? mei;

  /// Portfólio, certificados e formação aprovados pela equipe.
  final List<DocumentoPro> documentos;

  Pro comDistancia(double km) => Pro(
        id: id,
        name: name,
        full: full,
        job: job,
        area: area,
        district: district,
        distance: km,
        verified: verified,
        services: services,
        terms: terms,
        photoIndex: photoIndex,
        photoUrl: photoUrl,
        headline: headline,
        qualifications: qualifications,
        serves: serves,
        neighborhoods: neighborhoods,
        about: about,
        whatsapp: whatsapp,
        mei: mei,
        documentos: documentos,
      );

  /// Junta o que só vem na consulta de um perfil (sobre, WhatsApp...).
  Pro comDetalhes({
    String? about,
    String? whatsapp,
    List<String>? qualifications,
    List<String>? serves,
    List<String>? neighborhoods,
    List<DocumentoPro>? documentos,
  }) {
    return Pro(
      id: id,
      name: name,
      full: full,
      job: job,
      area: area,
      district: district,
      distance: distance,
      verified: verified,
      services: services,
      terms: terms,
      photoIndex: photoIndex,
      photoUrl: photoUrl,
      headline: headline,
      mei: mei,
      about: about ?? this.about,
      whatsapp: whatsapp ?? this.whatsapp,
      qualifications: qualifications ?? this.qualifications,
      serves: serves ?? this.serves,
      neighborhoods: neighborhoods ?? this.neighborhoods,
      documentos: documentos ?? this.documentos,
    );
  }
}

/// Um ponto no mapa. A posição é sempre aproximada.
class Ponto {
  const Ponto(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

/// Filtros da busca (initialFilters do ReparaApp.tsx).
class Filters {
  const Filters({
    this.area = '',
    this.district = '',
    this.radius = 0,
    this.verified = false,
    this.sort = 'distance',
  });

  final String area;
  final String district;

  /// Em km; 0 = sem limite.
  final double radius;
  final bool verified;
  final String sort;

  Filters copyWith({String? area, String? district, double? radius, bool? verified, String? sort}) {
    return Filters(
      area: area ?? this.area,
      district: district ?? this.district,
      radius: radius ?? this.radius,
      verified: verified ?? this.verified,
      sort: sort ?? this.sort,
    );
  }

  /// Algum filtro ligado (fora a ordenação)? Mostra a bolinha amarela no botão de filtro.
  bool get hasActive => area.isNotEmpty || district.isNotEmpty || radius != 0 || verified;
}

/// Localização escolhida no painel "Onde você está?" ou tocando no mapa.
class Localizacao {
  const Localizacao({
    required this.modo,
    required this.bairro,
    required this.ativa,
    this.latitude,
    this.longitude,
    this.rotulo,
  });

  /// 'gps', 'digitado' (rua ou bairro escolhido) ou 'mapa' (ponto tocado no mapa).
  final String modo;
  final String bairro;
  final bool ativa;
  final double? latitude;
  final double? longitude;

  /// Texto mostrado no app quando a pessoa digitou uma rua ("Rua X, Centro").
  final String? rotulo;

  bool get isGps => modo == 'gps';
  bool get isMapa => modo == 'mapa';

  Localizacao copyWith({bool? ativa}) {
    return Localizacao(
      modo: modo,
      bairro: bairro,
      ativa: ativa ?? this.ativa,
      latitude: latitude,
      longitude: longitude,
      rotulo: rotulo,
    );
  }
}
