/// Portfólio, certificados e formação do prestador.
///
/// Cada perfil tem até [kMaxDocumentos] itens. Todo item entra "em análise" e só
/// aparece para os clientes depois que a equipe aprova.
library;

const int kMaxDocumentos = 5;

/// Tamanho máximo de cada imagem (o bucket "documentos" também recusa acima disso).
const int kMaxBytesDocumento = 3 * 1024 * 1024;

enum TipoDocumento {
  portfolio('PORTFOLIO', 'Portfólio', 'Fotos de trabalhos que você já fez', 'Título do trabalho',
      'Ex.: Identidade visual de uma padaria'),
  certificado('CERTIFICADO', 'Certificado', 'Cursos e treinamentos', 'Nome que aparece no certificado',
      'Ex.: Curso de Instalações Elétricas Residenciais'),
  graduacao('GRADUACAO', 'Graduação', 'Diploma técnico ou superior', 'Nome do curso, como está no diploma',
      'Ex.: Tecnólogo em Design Gráfico'),
  outro('OUTRO', 'Outro', 'Qualquer outro comprovante', 'Nome do item', 'Ex.: Carteira profissional');

  const TipoDocumento(this.valor, this.rotulo, this.dica, this.rotuloDoNome, this.exemploDoNome);

  /// Como o banco guarda.
  final String valor;
  final String rotulo;
  final String dica;

  /// Como o campo do nome se chama para este tipo (o texto que aparece no perfil).
  final String rotuloDoNome;
  final String exemploDoNome;

  static TipoDocumento de(String? valor) =>
      TipoDocumento.values.firstWhere((t) => t.valor == valor, orElse: () => TipoDocumento.outro);
}

enum SituacaoDocumento {
  pendente('PENDENTE', 'Em análise'),
  aprovado('APROVADO', 'Aprovado'),
  rejeitado('REJEITADO', 'Não aprovado');

  const SituacaoDocumento(this.valor, this.rotulo);
  final String valor;
  final String rotulo;

  static SituacaoDocumento de(String? valor) =>
      SituacaoDocumento.values.firstWhere((s) => s.valor == valor, orElse: () => SituacaoDocumento.pendente);
}

/// Item aprovado, como o cliente vê no perfil.
class DocumentoPro {
  const DocumentoPro({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.url,
    this.descricao,
  });

  final String id;
  final TipoDocumento tipo;
  final String titulo;
  final String? descricao;

  /// Endereço temporário (assinado) da imagem.
  final String url;
}

/// Item do próprio prestador, em qualquer situação.
class MeuDocumento {
  const MeuDocumento({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.caminho,
    required this.situacao,
    this.descricao,
    this.motivo,
    this.url,
  });

  final String id;
  final TipoDocumento tipo;
  final String titulo;
  final String? descricao;

  /// Caminho do arquivo no bucket "documentos".
  final String caminho;
  final SituacaoDocumento situacao;

  /// Por que a equipe recusou (só quando [situacao] é rejeitado).
  final String? motivo;
  final String? url;
}

/// Extensão aceita pelo servidor para o arquivo escolhido.
String extensaoDeImagem(String nome) {
  final ponto = nome.lastIndexOf('.');
  final ext = ponto >= 0 ? nome.substring(ponto + 1).toLowerCase() : 'jpg';
  return switch (ext) {
    'png' => 'png',
    'webp' => 'webp',
    _ => 'jpg',
  };
}
