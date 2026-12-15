import { MODO_DEMO, supabase } from '../lib/supabase';
import * as demo from './demo';
import type {
  Categoria,
  Chamado,
  Dispositivo,
  Documento,
  Evento,
  Localidade,
  Mensagem,
  Moderacao,
  Prestador,
  ResumoPainel,
  Servico,
  StatusChamado,
  StatusDocumento,
  StatusModeracao,
} from './tipos';

// Todas as consultas do painel. As regras de acesso estão no banco: uma conta
// que não seja administradora recebe listas vazias ou erro de permissão.

function falhar(erro: unknown): never {
  throw erro;
}

// ---------------------------------------------------------------- Dashboard
export async function resumoDoPainel(inicio: string, fim: string): Promise<ResumoPainel> {
  if (MODO_DEMO) return demo.resumoDoPainel(inicio, fim);
  const { data, error } = await supabase.rpc('painel_resumo', { p_inicio: inicio, p_fim: fim });
  if (error) falhar(error);
  return data as ResumoPainel;
}

// ---------------------------------------------------------------- Aprovações
const CAMPOS_PRESTADOR = '*, categorias(nome), localidades(nome)';

export async function listarPrestadores(status: StatusModeracao): Promise<Prestador[]> {
  if (MODO_DEMO) return demo.listarPrestadores(status);
  const { data, error } = await supabase
    .from('prestadores')
    .select(CAMPOS_PRESTADOR)
    .eq('status', status)
    // Pendentes: o mais antigo primeiro (fila). Demais: o mais recente primeiro.
    .order(status === 'PENDENTE' ? 'atualizado_em' : 'moderado_em', { ascending: status === 'PENDENTE', nullsFirst: false })
    .limit(500);
  if (error) falhar(error);
  return data as Prestador[];
}

export async function contarPorStatus(): Promise<Record<StatusModeracao, number>> {
  if (MODO_DEMO) return demo.contarPorStatus();
  const status: StatusModeracao[] = ['PENDENTE', 'APROVADO', 'REJEITADO', 'INATIVO'];
  const contagens = await Promise.all(
    status.map((s) => supabase.from('prestadores').select('id', { count: 'exact', head: true }).eq('status', s)),
  );
  return Object.fromEntries(status.map((s, i) => [s, contagens[i].count ?? 0])) as Record<StatusModeracao, number>;
}

export async function historicoDoPrestador(id: string): Promise<Moderacao[]> {
  if (MODO_DEMO) return demo.historicoDoPrestador(id);
  const { data, error } = await supabase
    .from('moderacoes')
    .select('id, status_anterior, status_novo, motivo, feito_em')
    .eq('prestador_id', id)
    .order('feito_em', { ascending: false });
  if (error) falhar(error);
  return data as Moderacao[];
}

export async function moderar(id: string, status: StatusModeracao, motivo?: string): Promise<void> {
  if (MODO_DEMO) return demo.moderar(id, status, motivo);
  const { error } = await supabase.rpc('moderar_prestador', { p_id: id, p_status: status, p_motivo: motivo ?? null });
  if (error) falhar(error);
}

export async function marcarVerificado(id: string, verificado: boolean): Promise<void> {
  if (MODO_DEMO) return demo.marcarVerificado(id, verificado);
  const { error } = await supabase.from('prestadores').update({ verificado }).eq('id', id);
  if (error) falhar(error);
}

// ---------------------------------------------------------------- Documentos
const CAMPOS_DOCUMENTO = '*, prestadores(nome_comercial, nome_completo, profissao, status, avatar_path)';

export async function listarDocumentos(status: StatusDocumento): Promise<Documento[]> {
  if (MODO_DEMO) return demo.listarDocumentos(status);
  const { data, error } = await supabase
    .from('documentos_prestador')
    .select(CAMPOS_DOCUMENTO)
    .eq('status', status)
    // Fila: o mais antigo primeiro. Aprovados e recusados: o mais recente primeiro.
    .order(status === 'PENDENTE' ? 'criado_em' : 'moderado_em', { ascending: status === 'PENDENTE', nullsFirst: false })
    .limit(300);
  if (error) falhar(error);
  return data as unknown as Documento[];
}

export async function contarDocumentos(): Promise<Record<StatusDocumento, number>> {
  if (MODO_DEMO) return demo.contarDocumentos();
  const status: StatusDocumento[] = ['PENDENTE', 'APROVADO', 'REJEITADO'];
  const contagens = await Promise.all(
    status.map((s) => supabase.from('documentos_prestador').select('id', { count: 'exact', head: true }).eq('status', s)),
  );
  return Object.fromEntries(status.map((s, i) => [s, contagens[i].count ?? 0])) as Record<StatusDocumento, number>;
}

/** Endereços temporários (1 hora) das imagens, que ficam num bucket privado. */
export async function urlsDosDocumentos(caminhos: string[]): Promise<Record<string, string>> {
  if (MODO_DEMO) return demo.urlsDosDocumentos(caminhos);
  if (!caminhos.length) return {};
  const { data, error } = await supabase.storage.from('documentos').createSignedUrls(caminhos, 3600);
  if (error) falhar(error);
  const urls: Record<string, string> = {};
  for (const item of data ?? []) if (item.path && item.signedUrl) urls[item.path] = item.signedUrl;
  return urls;
}

export async function moderarDocumento(id: string, status: StatusDocumento, motivo?: string): Promise<void> {
  if (MODO_DEMO) return demo.moderarDocumento(id, status, motivo);
  const { error } = await supabase.rpc('moderar_documento', { p_id: id, p_status: status, p_motivo: motivo ?? null });
  if (error) falhar(error);
}

// ---------------------------------------------------------------- Suporte
export async function listarChamados(status: StatusChamado[] | null): Promise<Chamado[]> {
  if (MODO_DEMO) return demo.listarChamados(status);
  let consulta = supabase
    .from('chamados_suporte')
    .select('*, prestadores(nome_comercial, nome_completo, whatsapp, status)')
    .order('atualizado_em', { ascending: false })
    .limit(300);
  if (status) consulta = consulta.in('status', status);
  const { data, error } = await consulta;
  if (error) falhar(error);
  return data as Chamado[];
}

export async function mensagensDoChamado(id: number): Promise<Mensagem[]> {
  if (MODO_DEMO) return demo.mensagensDoChamado(id);
  const { data, error } = await supabase
    .from('mensagens_suporte')
    .select('id, autor, texto, criado_em')
    .eq('chamado_id', id)
    .order('criado_em');
  if (error) falhar(error);
  return data as Mensagem[];
}

export async function responder(id: number, texto: string): Promise<void> {
  if (MODO_DEMO) return demo.responder(id, texto);
  const { error } = await supabase.from('mensagens_suporte').insert({ chamado_id: id, autor: 'ADMIN', texto: texto.trim() });
  if (error) falhar(error);
}

export async function atualizarChamado(
  id: number,
  campos: Partial<Pick<Chamado, 'status' | 'prioridade'>>,
): Promise<void> {
  if (MODO_DEMO) return demo.atualizarChamado(id, campos);
  const { error } = await supabase.from('chamados_suporte').update(campos).eq('id', id);
  if (error) falhar(error);
}

// ---------------------------------------------------------------- Serviços
export async function listarCategorias(): Promise<(Categoria & { prestadores: { count: number }[] })[]> {
  if (MODO_DEMO) return demo.listarCategorias();
  const { data, error } = await supabase
    .from('categorias')
    .select('id, slug, nome, icone, ordem, ativo, prestadores(count)')
    .order('ordem')
    .order('nome');
  if (error) falhar(error);
  return data as (Categoria & { prestadores: { count: number }[] })[];
}

export async function salvarCategoria(categoria: Partial<Categoria> & { nome: string }): Promise<void> {
  if (MODO_DEMO) return demo.salvarCategoria(categoria, categoria.slug ?? criarSlug(categoria.nome));
  const { id, ...campos } = categoria;
  const { error } = id
    ? await supabase.from('categorias').update(campos).eq('id', id)
    : await supabase.from('categorias').insert({ ...campos, slug: campos.slug ?? criarSlug(campos.nome) });
  if (error) falhar(error);
}

export async function listarServicos(categoriaId: number): Promise<Servico[]> {
  if (MODO_DEMO) return demo.listarServicos(categoriaId);
  const { data, error } = await supabase
    .from('servicos')
    .select('*')
    .eq('categoria_id', categoriaId)
    .order('ordem')
    .order('nome');
  if (error) falhar(error);
  return data as Servico[];
}

export async function salvarServico(servico: Partial<Servico> & { categoria_id: number; nome: string }): Promise<void> {
  if (MODO_DEMO) return demo.salvarServico(servico);
  const { id, ...campos } = servico;
  const { error } = id
    ? await supabase.from('servicos').update(campos).eq('id', id)
    : await supabase.from('servicos').insert(campos);
  if (error) falhar(error);
}

export async function excluirServico(id: number): Promise<void> {
  if (MODO_DEMO) return demo.excluirServico(id);
  const { error } = await supabase.from('servicos').delete().eq('id', id);
  if (error) falhar(error);
}

export function criarSlug(texto: string): string {
  return texto
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '');
}

// ---------------------------------------------------------------- Bairros
export async function listarLocalidades(): Promise<Localidade[]> {
  if (MODO_DEMO) return demo.listarLocalidades();
  const { data, error } = await supabase
    .from('localidades')
    .select('id, nome, tipo, latitude, longitude, ativo, prestadores(count)')
    .order('nome');
  if (error) falhar(error);
  return data as Localidade[];
}

export async function salvarLocalidade(localidade: Partial<Omit<Localidade, 'prestadores'>> & { nome: string }): Promise<void> {
  if (MODO_DEMO) return demo.salvarLocalidade(localidade);
  const { id, ...campos } = localidade;
  const { error } = id
    ? await supabase.from('localidades').update(campos).eq('id', id)
    : await supabase.from('localidades').insert(campos);
  if (error) falhar(error);
}

// ---------------------------------------------------------------- Clientes
export async function listarDispositivos(inicio: string, fim: string): Promise<Dispositivo[]> {
  if (MODO_DEMO) return demo.listarDispositivos(inicio, fim);
  const { data, error } = await supabase.rpc('painel_dispositivos', { p_inicio: inicio, p_fim: fim, p_limite: 500 });
  if (error) falhar(error);
  return data as Dispositivo[];
}

export async function eventosDoDispositivo(dispositivoId: string): Promise<Evento[]> {
  if (MODO_DEMO) return demo.eventosDoDispositivo(dispositivoId);
  const { data, error } = await supabase
    .from('eventos_app')
    .select('id, tipo, termo_busca, criado_em, categorias(nome), prestadores(nome_comercial, nome_completo)')
    .eq('dispositivo_id', dispositivoId)
    .order('criado_em', { ascending: false })
    .limit(200);
  if (error) falhar(error);
  return data as unknown as Evento[];
}
