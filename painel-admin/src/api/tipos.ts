// Espelha o banco do app: pasta supabase/migrations do projeto Flutter.

export type StatusModeracao = 'PENDENTE' | 'APROVADO' | 'REJEITADO' | 'INATIVO';
export type StatusChamado = 'ABERTO' | 'EM_ATENDIMENTO' | 'RESOLVIDO' | 'FECHADO';
export type CategoriaChamado = 'CADASTRO' | 'DENUNCIA' | 'DUVIDA' | 'PROBLEMA_TECNICO' | 'SUGESTAO' | 'OUTRO';
export type TipoDocumento = 'PORTFOLIO' | 'CERTIFICADO' | 'GRADUACAO' | 'OUTRO';
export type StatusDocumento = 'PENDENTE' | 'APROVADO' | 'REJEITADO';
export type TipoEvento = 'ABERTURA_APP' | 'BUSCA' | 'FILTRO_CATEGORIA' | 'VISUALIZACAO_PERFIL' | 'CONTATO_WHATSAPP';

export type Categoria = {
  id: number;
  slug: string;
  nome: string;
  icone: string;
  ordem: number;
  ativo: boolean;
};

export type Servico = {
  id: number;
  categoria_id: number;
  nome: string;
  descricao: string | null;
  ativo: boolean;
  ordem: number;
};

export type Prestador = {
  id: string;
  user_id: string | null;
  nome_completo: string;
  nome_comercial: string | null;
  cpf_cnpj: string | null;
  mei: boolean;
  profissao: string;
  destaque: string | null;
  sobre: string | null;
  categoria_id: number;
  servicos: string[];
  qualificacoes: string[];
  atende: string[];
  whatsapp: string;
  avatar_path: string | null;
  localidade_id: number | null;
  bairros_atendidos: string[];
  latitude: number | null;
  longitude: number | null;
  /** Só a equipe vê: nunca aparece no app. */
  endereco: string | null;
  /** O prestador aceitou aparecer no mapa com a própria posição (aproximada). */
  mostrar_no_mapa: boolean;
  status: StatusModeracao;
  motivo_rejeicao: string | null;
  verificado: boolean;
  cadastrado_por_admin: boolean;
  moderado_em: string | null;
  aceite_lgpd_versao: string;
  aceite_lgpd_em: string;
  criado_em: string;
  atualizado_em: string;
  categorias: { nome: string } | null;
  localidades: { nome: string } | null;
};

/** Portfólio, certificado ou formação enviado pelo prestador (até 5 por perfil). */
export type Documento = {
  id: string;
  prestador_id: string;
  tipo: TipoDocumento;
  titulo: string;
  descricao: string | null;
  /** Caminho no bucket privado "documentos": só se abre por endereço assinado. */
  arquivo_path: string;
  status: StatusDocumento;
  motivo_rejeicao: string | null;
  moderado_em: string | null;
  criado_em: string;
  prestadores: {
    nome_comercial: string | null;
    nome_completo: string;
    profissao: string;
    status: StatusModeracao;
    avatar_path: string | null;
  } | null;
};

export type TipoLocalidade = 'BAIRRO' | 'DISTRITO' | 'SITIO';

export type Localidade = {
  id: number;
  nome: string;
  tipo: TipoLocalidade;
  latitude: number | null;
  longitude: number | null;
  ativo: boolean;
  prestadores: { count: number }[];
};

export type Moderacao = {
  id: number;
  status_anterior: StatusModeracao | null;
  status_novo: StatusModeracao;
  motivo: string | null;
  feito_em: string;
};

export type Chamado = {
  id: number;
  origem: 'CLIENTE' | 'PRESTADOR';
  user_id: string | null;
  prestador_id: string | null;
  dispositivo_id: string | null;
  nome_contato: string | null;
  contato: string | null;
  categoria: CategoriaChamado;
  assunto: string;
  status: StatusChamado;
  prioridade: 'BAIXA' | 'NORMAL' | 'ALTA';
  responsavel_id: string | null;
  criado_em: string;
  atualizado_em: string;
  resolvido_em: string | null;
  prestadores: { nome_comercial: string | null; nome_completo: string; whatsapp: string; status: StatusModeracao } | null;
};

export type Mensagem = {
  id: number;
  autor: 'USUARIO' | 'ADMIN';
  texto: string;
  criado_em: string;
};

export type ResumoPainel = {
  totais: {
    dispositivos: number;
    buscas: number;
    visualizacoes: number;
    contatos: number;
    prestadores_aprovados: number;
    prestadores_pendentes: number;
    novos_prestadores: number;
    chamados_abertos: number;
  };
  por_categoria: { nome: string; slug: string; contatos: number; visualizacoes: number; buscas: number; prestadores: number }[];
  termos: { termo: string; total: number }[];
  por_dia: { dia: string; buscas: number; visualizacoes: number; contatos: number; dispositivos: number }[];
  por_dia_semana: { dia_semana: number; contatos: number; acessos: number }[];
  por_hora: { hora: number; acessos: number }[];
  chamados_por_categoria: { categoria: CategoriaChamado; total: number }[];
};

export type Dispositivo = {
  dispositivo_id: string;
  plataforma: 'android' | 'ios' | 'web' | null;
  primeiro_acesso: string;
  ultimo_acesso: string;
  eventos: number;
  buscas: number;
  visualizacoes: number;
  contatos: number;
};

export type Evento = {
  id: number;
  tipo: TipoEvento;
  termo_busca: string | null;
  criado_em: string;
  categorias: { nome: string } | null;
  prestadores: { nome_comercial: string | null; nome_completo: string } | null;
};

export const ROTULO_LOCALIDADE: Record<TipoLocalidade, string> = {
  BAIRRO: 'Bairro',
  DISTRITO: 'Distrito',
  SITIO: 'Sítio',
};

export const ROTULO_STATUS: Record<StatusModeracao, string> = {
  PENDENTE: 'Pendente',
  APROVADO: 'Aprovado',
  REJEITADO: 'Rejeitado',
  INATIVO: 'Inativo',
};

export const ROTULO_CHAMADO: Record<StatusChamado, string> = {
  ABERTO: 'Aberto',
  EM_ATENDIMENTO: 'Em atendimento',
  RESOLVIDO: 'Resolvido',
  FECHADO: 'Fechado',
};

export const ROTULO_CATEGORIA_CHAMADO: Record<CategoriaChamado, string> = {
  CADASTRO: 'Cadastro',
  DENUNCIA: 'Denúncia',
  DUVIDA: 'Dúvida',
  PROBLEMA_TECNICO: 'Problema técnico',
  SUGESTAO: 'Sugestão',
  OUTRO: 'Outro',
};

export const ROTULO_EVENTO: Record<TipoEvento, string> = {
  ABERTURA_APP: 'Abriu o app',
  BUSCA: 'Buscou',
  FILTRO_CATEGORIA: 'Filtrou categoria',
  VISUALIZACAO_PERFIL: 'Viu o perfil de',
  CONTATO_WHATSAPP: 'Chamou no WhatsApp',
};

export const ROTULO_TIPO_DOCUMENTO: Record<TipoDocumento, string> = {
  PORTFOLIO: 'Portfólio',
  CERTIFICADO: 'Certificado',
  GRADUACAO: 'Graduação',
  OUTRO: 'Outro',
};

export const ROTULO_STATUS_DOCUMENTO: Record<StatusDocumento, string> = {
  PENDENTE: 'Em análise',
  APROVADO: 'Aprovados',
  REJEITADO: 'Recusados',
};
