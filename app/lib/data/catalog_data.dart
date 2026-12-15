import 'models.dart';

/// Área de atuação + nome do ícone (lib/areas.ts do Make).
class AreaInfo {
  const AreaInfo(this.name, this.icon);
  final String name;
  final String icon;
}

/// Começa com as áreas do design; com o servidor ligado, é trocada pelas
/// categorias cadastradas no painel administrativo.
List<AreaInfo> kAreas = <AreaInfo>[
  AreaInfo('Elétrica', 'zap'),
  AreaInfo('Construção', 'brick'),
  AreaInfo('Reparos', 'wrench'),
  AreaInfo('Limpeza e Jardim', 'brush'),
  AreaInfo('Beleza e Moda', 'sparkles'),
  AreaInfo('Alimentação', 'cake'),
  AreaInfo('Digital', 'palette'),
];

List<String> get kAreaNames => kAreas.map((a) => a.name).toList();

String iconForArea(String area) {
  for (final a in kAreas) {
    if (a.name == area) return a.icon;
  }
  return 'wrench';
}

/// Idem: com o servidor, vem da tabela de bairros.
List<String> kBairros = <String>[
  'Vila Aroeira',
  'São Sebastião',
  'Moreira',
  'Cohab',
  'Centro',
  'Vila Nova',
  'Paraíso',
  'Alto da Esperança',
];

/// Tipo de cada localidade cadastrada: BAIRRO, DISTRITO ou SITIO (zona rural).
/// Vazio até o servidor responder; o que não estiver aqui conta como bairro.
Map<String, String> kLocalidadeTipo = <String, String>{};

/// Onde o prestador pode dizer que atende (o banco só aceita estas três).
const List<String> kOpcoesAtende = <String>['Casas', 'Comércios', 'Zona rural'];

/// Quantas localidades atendidas cada perfil pode listar (limite do banco).
const int kMaxBairrosAtendidos = 20;

/// Centro de cada bairro com coordenada conhecida (vazio até o servidor responder).
Map<String, Ponto> kBairroPontos = <String, Ponto>{};

const Ponto kCentroAcopiara = Ponto(-6.0917, -39.45);

/// Coordenadas aproximadas, usadas SÓ no modo de demonstração.
const Map<String, Ponto> kDemoBairroPontos = <String, Ponto>{
  'Centro': Ponto(-6.0917, -39.45),
  'Paraíso': Ponto(-6.0958, -39.4467),
  'Cohab': Ponto(-6.0853, -39.4577),
  'São Sebastião': Ponto(-6.0993, -39.4537),
  'Vila Aroeira': Ponto(-6.0873, -39.4397),
  'Vila Nova': Ponto(-6.0933, -39.4617),
  'Moreira': Ponto(-6.0823, -39.4437),
  'Alto da Esperança': Ponto(-6.1023, -39.4457),
};

/// Serviços sugeridos por área, para o cadastro do prestador.
Map<String, List<String>> kServicosPorArea = <String, List<String>>{
  'Elétrica': <String>[
    'Instalação de tomadas e interruptores',
    'Troca de disjuntor e quadro de energia',
    'Instalação de chuveiro e ventilador'
  ],
  'Construção': <String>['Pedreiro', 'Pintura', 'Instalação de piso e revestimento'],
  'Reparos': <String>['Encanamento e vazamentos', 'Montagem de móveis', 'Conserto de eletrodomésticos'],
  'Limpeza e Jardim': <String>['Faxina residencial', 'Jardinagem e poda'],
  'Beleza e Moda': <String>['Manicure e pedicure', 'Cabeleireiro', 'Costura e ajustes'],
  'Alimentação': <String>['Bolos e confeitaria', 'Salgados para festas'],
  'Digital': <String>['Design gráfico', 'Manutenção de celular e computador'],
};

const List<String> kMaisProcurados = <String>[
  'Vazamento',
  'Chuveiro queimado',
  'Pintar parede',
  'Diarista',
  'Ar-condicionado',
  'Bolo de festa',
  'Costura',
];

/// Profissionais de exemplo do Make (demoPros).
const List<Pro> kDemoPros = <Pro>[
  Pro(
    id: '1',
    name: 'Carlos Silva',
    full: 'Carlos Alberto da Silva',
    job: 'Eletricista',
    area: 'Elétrica',
    district: 'Centro',
    distance: 0.5,
    verified: true,
    photoIndex: 0,
    services: <String>['Instalação elétrica', 'Troca de chuveiro', 'Quadro de energia'],
    qualifications: <String>['Técnico em instalações elétricas', 'Técnico em troca de lâmpadas'],
    serves: <String>['Casas', 'Comércios', 'Zona rural'],
    terms: 'chuveiro queimado instalação tomada luz energia',
  ),
  Pro(
    id: '2',
    name: 'Ana Santos',
    full: 'Ana Maria dos Santos',
    job: 'Encanadora',
    area: 'Construção',
    district: 'Paraíso',
    distance: 0.9,
    verified: true,
    photoIndex: 1,
    services: <String>['Reparo de vazamentos', 'Instalação de torneiras', 'Desentupimento'],
    terms: 'vazamento cano pia torneira hidráulica',
  ),
  Pro(
    id: '3',
    name: 'José Oliveira',
    full: 'José Francisco de Oliveira',
    job: 'Pedreiro',
    area: 'Construção',
    district: 'Cohab',
    distance: 1.2,
    verified: false,
    photoIndex: 2,
    services: <String>['Pequenas reformas', 'Alvenaria', 'Assentamento de pisos'],
    terms: 'obra reforma parede piso',
  ),
  Pro(
    id: '4',
    name: 'Marcos Lima',
    full: 'Marcos Antônio Lima',
    job: 'Pintor',
    area: 'Construção',
    district: 'São Sebastião',
    distance: 1.8,
    verified: true,
    services: <String>['Pintura residencial', 'Texturas', 'Acabamento'],
    terms: 'pintar parede tinta',
  ),
  Pro(
    id: '5',
    name: 'Nanda Nails',
    full: 'Fernanda Costa Alves',
    job: 'Manicure',
    area: 'Beleza e Moda',
    district: 'Vila Aroeira',
    distance: 2.1,
    verified: true,
    photoIndex: 4,
    services: <String>['Manicure', 'Pedicure', 'Esmaltação em gel'],
    terms: 'unha beleza esmalte',
  ),
  Pro(
    id: '6',
    name: 'Doces da Rita',
    full: 'Rita de Cássia Souza',
    job: 'Confeiteira',
    area: 'Alimentação',
    district: 'Alto da Esperança',
    distance: 2.4,
    verified: false,
    photoIndex: 5,
    services: <String>['Bolos de festa', 'Docinhos', 'Bolos caseiros'],
    terms: 'bolo de festa aniversário doce',
  ),
];
