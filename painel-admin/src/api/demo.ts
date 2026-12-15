// MODO DEMONSTRAÇÃO: dados fictícios em memória para ver o painel sem Supabase.
// Só é usado com `npm run demo` (VITE_MODO_DEMO=true). Nada aqui é salvo:
// recarregar a página volta tudo ao início. Fica fora do site publicado.
import type {
  Categoria,
  CategoriaChamado,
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
  TipoDocumento,
  TipoEvento,
} from './tipos';

type EventoInterno = Evento & { dispositivo_id: string; plataforma: Dispositivo['plataforma']; categoria_id: number | null; dia: string; hora: number; dow: number };
type LocalidadeDemo = Omit<Localidade, 'prestadores'>;
type Estado = {
  localidades: LocalidadeDemo[];
  categorias: Categoria[];
  servicos: Servico[];
  prestadores: Prestador[];
  documentos: Documento[];
  moderacoes: (Moderacao & { prestador_id: string })[];
  chamados: Chamado[];
  mensagens: (Mensagem & { chamado_id: number })[];
  eventos: EventoInterno[];
};

let cache: Estado | null = null;
let proximoId = 1000;
const espera = () => new Promise((r) => setTimeout(r, 250)); // simula a rede

// Gerador pseudoaleatório com semente fixa: os números são sempre os mesmos.
function sorteador(semente: number) {
  return () => {
    semente = (semente * 1664525 + 1013904223) % 4294967296;
    return semente / 4294967296;
  };
}

const FUSO = 'America/Fortaleza';
const diaLocal = (d: Date) => d.toLocaleDateString('sv-SE', { timeZone: FUSO });
const horaLocal = (d: Date) => Number(d.toLocaleString('en-US', { timeZone: FUSO, hour: '2-digit', hour12: false })) % 24;

function estado(): Estado {
  if (cache) return cache;
  const r = sorteador(42);
  const escolher = <T,>(lista: T[]) => lista[Math.floor(r() * lista.length)];
  const agora = Date.now();
  const atras = (dias: number, horas = 0) => new Date(agora - dias * 86400000 - horas * 3600000).toISOString();

  const categorias: Categoria[] = [
    ['eletrica', 'Elétrica', 'zap'],
    ['construcao', 'Construção', 'brick'],
    ['reparos', 'Reparos', 'wrench'],
    ['limpeza-e-jardim', 'Limpeza e Jardim', 'brush'],
    ['beleza-e-moda', 'Beleza e Moda', 'sparkles'],
    ['alimentacao', 'Alimentação', 'cake'],
    ['digital', 'Digital', 'palette'],
  ].map(([slug, nome, icone], i) => ({ id: i + 1, slug, nome, icone, ordem: i + 1, ativo: true }));

  const servicosBase: [number, string][] = [
    [1, 'Instalação de tomadas e interruptores'], [1, 'Troca de disjuntor e quadro de energia'], [1, 'Instalação de chuveiro e ventilador'],
    [2, 'Pedreiro'], [2, 'Pintura'], [2, 'Instalação de piso e revestimento'],
    [3, 'Encanamento e vazamentos'], [3, 'Montagem de móveis'], [3, 'Conserto de eletrodomésticos'],
    [4, 'Faxina residencial'], [4, 'Jardinagem e poda'],
    [5, 'Manicure e pedicure'], [5, 'Cabeleireiro'], [5, 'Costura e ajustes'],
    [6, 'Bolos e confeitaria'], [6, 'Salgados para festas'],
    [7, 'Design gráfico'], [7, 'Manutenção de celular e computador'],
  ];
  const servicos: Servico[] = servicosBase.map(([categoria_id, nome], i) => ({ id: i + 1, categoria_id, nome, descricao: null, ativo: true, ordem: i + 1 }));

  const pessoas: [string, string | null, string, number, StatusModeracao, string, boolean][] = [
    ['José Ferreira da Silva', 'Zé Elétrica', 'Eletricista', 1, 'APROVADO', 'Atendo emergências 24h', true],
    ['Antônio Carlos Lima', 'Toinho Encanador', 'Encanador', 3, 'APROVADO', 'Vazamento? Me chama.', true],
    ['Maria de Fátima Souza', 'Maria Unhas', 'Manicure', 5, 'APROVADO', 'Atendo em domicílio', false],
    ['Francisca Alves', 'Doces da Chica', 'Confeiteira', 6, 'APROVADO', 'Bolos sob encomenda', false],
    ['Raimundo Nonato Costa', null, 'Pedreiro', 2, 'APROVADO', '', false],
    ['Ana Paula Rocha', 'AP Design', 'Designer', 7, 'APROVADO', 'Logos e artes para redes sociais', false],
    ['Carlos Mendes', 'Carlinhos Jardins', 'Jardineiro', 4, 'PENDENTE', 'Poda e limpeza de terreno', false],
    ['Luiza Martins', 'Lu Costura', 'Costureira', 5, 'PENDENTE', 'Ajustes no mesmo dia', false],
    ['Francisco das Chagas', 'Chico Pinturas', 'Pintor', 2, 'PENDENTE', 'Pintura residencial e comercial', false],
    ['Pedro Henrique Sousa', 'PH Celulares', 'Técnico de celular', 7, 'REJEITADO', 'Conserto na hora', false],
    ['Joana Darc Pereira', 'Joana Faxinas', 'Diarista', 4, 'INATIVO', 'Faxina completa', false],
  ];
  // Os mesmos bairros do app. Só alguns têm coordenada, para o aviso aparecer.
  const coordenadas: Record<string, [number, number]> = { Centro: [-6.0917, -39.45], 'Vila Aroeira': [-6.0968, -39.4532], Moreira: [-6.0871, -39.4461] };
  const localidades: LocalidadeDemo[] = ['Centro', 'Vila Aroeira', 'São Sebastião', 'Moreira', 'Cohab', 'Vila Nova', 'Paraíso', 'Alto da Esperança'].map(
    (nome, i) => ({ id: i + 1, nome, tipo: 'BAIRRO', latitude: coordenadas[nome]?.[0] ?? null, longitude: coordenadas[nome]?.[1] ?? null, ativo: true }),
  );
  const bairros = localidades.map((l) => l.nome);
  const prestadores: Prestador[] = pessoas.map(([nome, comercial, profissao, cat, status, destaque, verificado], i) => {
    const criado = atras(40 - i * 3, i);
    return {
      id: `demo-${i + 1}`,
      user_id: `user-${i + 1}`,
      nome_completo: nome,
      nome_comercial: comercial,
      cpf_cnpj: String(10000000000 + Math.floor(r() * 89999999999)),
      mei: i % 3 === 0,
      profissao,
      destaque: destaque || null,
      sobre: `Trabalho como ${profissao.toLowerCase()} em Acopiara há ${3 + i} anos. Orçamento sem compromisso.`,
      categoria_id: cat,
      servicos: servicos.filter((s) => s.categoria_id === cat).slice(0, 2).map((s) => s.nome),
      qualificacoes: i % 2 ? ['Curso no SENAI'] : [],
      atende: i % 2 ? ['Casas', 'Comércios'] : ['Casas'],
      whatsapp: `558899${String(1000000 + i * 7919).slice(0, 7)}`,
      avatar_path: null,
      localidade_id: (i % bairros.length) + 1,
      bairros_atendidos: [bairros[i % bairros.length], bairros[(i + 2) % bairros.length]],
      latitude: i % 2 ? -6.09 : null,
      longitude: i % 2 ? -39.45 : null,
      endereco: `Rua ${i + 1} de Maio, ${100 + i * 7}`,
      mostrar_no_mapa: i % 2 === 1,
      status,
      motivo_rejeicao: status === 'REJEITADO' ? 'A foto do perfil não mostra o rosto.' : null,
      verificado,
      cadastrado_por_admin: i === 4,
      moderado_em: status === 'PENDENTE' ? null : atras(30 - i * 2),
      aceite_lgpd_versao: '2026-12',
      aceite_lgpd_em: criado,
      criado_em: criado,
      atualizado_em: status === 'PENDENTE' ? atras(i - 5, 2) : atras(30 - i * 2),
      categorias: { nome: categorias[cat - 1].nome },
      localidades: { nome: bairros[i % bairros.length] },
    };
  });

  // Portfólio e certificados: uns esperando análise, um já aprovado e um recusado.
  const documentosBase: [string, TipoDocumento, string, string | null, StatusDocumento, string | null][] = [
    ['demo-1', 'CERTIFICADO', 'Curso de NR-10 (segurança em eletricidade)', 'Senai Juazeiro, 40 horas, 2023', 'PENDENTE', null],
    ['demo-1', 'CERTIFICADO', 'Técnico em eletrotécnica', 'Diploma do curso técnico', 'PENDENTE', null],
    ['demo-6', 'PORTFOLIO', 'Identidade visual de uma padaria', 'Logotipo, cardápio e fachada', 'PENDENTE', null],
    ['demo-6', 'PORTFOLIO', 'Posts para Instagram de uma loja', null, 'APROVADO', null],
    ['demo-2', 'GRADUACAO', 'Técnico em edificações', 'IFCE, concluído em 2019', 'APROVADO', null],
    ['demo-3', 'CERTIFICADO', 'Curso de unhas em gel', 'Certificado desfocado, não dá para ler o nome', 'REJEITADO', 'A imagem está desfocada e não dá para ler o nome. Envie uma foto mais nítida.'],
  ];
  const documentos: Documento[] = documentosBase.map(([prestadorId, tipo, titulo, descricao, status, motivo], i) => {
    const dono = prestadores.find((x) => x.id === prestadorId)!;
    return {
      id: `doc-${i + 1}`,
      prestador_id: dono.id,
      tipo,
      titulo,
      descricao,
      arquivo_path: `demo/${i + 1}.jpg`,
      status,
      motivo_rejeicao: motivo,
      moderado_em: status === 'PENDENTE' ? null : atras(2 + i),
      criado_em: atras(i % 3, 3 + i),
      prestadores: { nome_comercial: dono.nome_comercial, nome_completo: dono.nome_completo, profissao: dono.profissao, status: dono.status, avatar_path: null },
    };
  });

  const moderacoes = prestadores.flatMap((p, i) => {
    const lista: (Moderacao & { prestador_id: string })[] = [
      { id: i * 10 + 1, prestador_id: p.id, status_anterior: null, status_novo: 'PENDENTE', motivo: null, feito_em: p.criado_em },
    ];
    if (p.status !== 'PENDENTE')
      lista.push({ id: i * 10 + 2, prestador_id: p.id, status_anterior: 'PENDENTE', status_novo: p.status, motivo: p.motivo_rejeicao, feito_em: p.moderado_em! });
    return lista;
  });

  const chamadosBase: [CategoriaChamado, string, StatusChamado, Chamado['prioridade'], 'CLIENTE' | 'PRESTADOR', string | null, string][] = [
    ['DENUNCIA', 'Prestador não apareceu no horário', 'ABERTO', 'ALTA', 'CLIENTE', 'demo-5', 'Combinei pelo WhatsApp e ele não veio nem avisou.'],
    ['CADASTRO', 'Não consigo trocar minha foto', 'EM_ATENDIMENTO', 'NORMAL', 'PRESTADOR', 'demo-3', 'Quando envio a foto aparece um erro.'],
    ['SUGESTAO', 'Colocar categoria de mecânico', 'ABERTO', 'NORMAL', 'CLIENTE', null, 'Seria bom ter mecânico de moto no app.'],
    ['DUVIDA', 'Como favoritar um profissional?', 'RESOLVIDO', 'BAIXA', 'CLIENTE', null, 'Não achei onde salvar meus favoritos.'],
    ['PROBLEMA_TECNICO', 'App fecha ao abrir o perfil', 'ABERTO', 'ALTA', 'CLIENTE', null, 'No meu celular Samsung o app fecha sozinho.'],
  ];
  const chamados: Chamado[] = chamadosBase.map(([categoria, assunto, status, prioridade, origem, prestadorId, _], i) => {
    const p = prestadores.find((x) => x.id === prestadorId) ?? null;
    return {
      id: 101 + i,
      origem,
      user_id: origem === 'PRESTADOR' ? p?.user_id ?? null : null,
      prestador_id: prestadorId,
      dispositivo_id: null,
      nome_contato: origem === 'CLIENTE' ? escolher(['Pedro', 'Rita', 'Marcos', null]) : null,
      contato: origem === 'CLIENTE' ? escolher(['88 99999-1111', 'rita@exemplo.com', null]) : null,
      categoria,
      assunto,
      status,
      prioridade,
      responsavel_id: status === 'ABERTO' ? null : 'admin',
      criado_em: atras(i * 3 + 1, 4),
      atualizado_em: atras(i * 2, 1),
      resolvido_em: status === 'RESOLVIDO' ? atras(i) : null,
      prestadores: p ? { nome_comercial: p.nome_comercial, nome_completo: p.nome_completo, whatsapp: p.whatsapp, status: p.status } : null,
    };
  });
  const mensagens = chamados.flatMap((c, i) => {
    const lista: (Mensagem & { chamado_id: number })[] = [{ id: i * 10 + 1, chamado_id: c.id, autor: 'USUARIO', texto: chamadosBase[i][6], criado_em: c.criado_em }];
    if (c.status !== 'ABERTO')
      lista.push({ id: i * 10 + 2, chamado_id: c.id, autor: 'ADMIN', texto: 'Olá! Já estamos verificando e retornamos em breve.', criado_em: c.atualizado_em });
    return lista;
  });

  // 60 dias de uso: mais de dia, mais em dias úteis, elétrica e reparos mais procurados.
  const aprovados = prestadores.filter((p) => p.status === 'APROVADO');
  const pesos = [5, 5, 4, 4, 3, 2, 2, 1, 1, 1, 0, 0];
  const termos = ['tomada queimada', 'vazamento na pia', 'chuveiro não esquenta', 'disjuntor desarmando', 'cano estourado',
    'unha em gel', 'bolo de aniversário', 'pedreiro', 'reforma banheiro', 'logo para loja', 'pintura casa', 'ventilador de teto'];
  const eventos: EventoInterno[] = [];
  let idEvento = 1;
  for (let d = 0; d < 180; d++) {
    const dispositivo = `${Math.floor(r() * 0xffffffff).toString(16).padStart(8, '0')}-demo-4${d.toString().padStart(3, '0')}-a000-${d.toString(16).padStart(12, '0')}`;
    const plataforma = escolher<Dispositivo['plataforma']>(['android', 'android', 'android', 'ios', 'web']);
    const sessoes = 1 + Math.floor(r() * 4);
    for (let s = 0; s < sessoes; s++) {
      const base = new Date(agora - Math.floor(r() * 60) * 86400000);
      const hora = 7 + Math.floor(r() * 15);
      base.setUTCHours(hora + 3, Math.floor(r() * 60)); // horário de Acopiara (UTC-3)
      if (base.getTime() > agora) base.setTime(agora - 3600000);
      if (base.getUTCDay() === 0 && r() < 0.5) continue;
      const alvo = aprovados[Math.min(aprovados.length - 1, Math.floor(Math.pow(r(), 1.6) * aprovados.length))];
      const termo = termos[Math.min(termos.length - 1, Math.floor(Math.pow(r(), 1.4) * termos.length))];
      void pesos;
      const sequencia: TipoEvento[] = ['ABERTURA_APP', 'BUSCA', 'VISUALIZACAO_PERFIL'];
      if (r() < 0.45) sequencia.push('CONTATO_WHATSAPP');
      sequencia.forEach((tipo, k) => {
        const quando = new Date(base.getTime() + k * 60000);
        const comPrestador = tipo === 'VISUALIZACAO_PERFIL' || tipo === 'CONTATO_WHATSAPP';
        eventos.push({
          id: idEvento++,
          tipo,
          termo_busca: tipo === 'BUSCA' ? termo : null,
          criado_em: quando.toISOString(),
          dispositivo_id: dispositivo,
          plataforma,
          categoria_id: tipo === 'ABERTURA_APP' ? null : alvo.categoria_id,
          categorias: tipo === 'ABERTURA_APP' ? null : alvo.categorias,
          prestadores: comPrestador ? { nome_comercial: alvo.nome_comercial, nome_completo: alvo.nome_completo } : null,
          dia: diaLocal(quando),
          hora: horaLocal(quando),
          dow: new Date(`${diaLocal(quando)}T12:00:00`).getDay(),
        });
      });
    }
  }

  cache = { localidades, categorias, servicos, prestadores, documentos, moderacoes, chamados, mensagens, eventos };
  return cache;
}

const clonar = <T,>(x: T): T => structuredClone(x);
const contar = <T,>(lista: T[], filtro: (x: T) => boolean) => lista.reduce((n, x) => n + (filtro(x) ? 1 : 0), 0);

// ---------------------------------------------------------------- Dashboard
export async function resumoDoPainel(inicio: string, fim: string): Promise<ResumoPainel> {
  await espera();
  const e = estado();
  const ev = e.eventos.filter((x) => x.dia >= inicio && x.dia <= fim);
  const dias: string[] = [];
  for (let d = new Date(`${inicio}T12:00:00`); diaLocal(d) <= fim; d.setDate(d.getDate() + 1)) dias.push(diaLocal(d));
  const termos = new Map<string, number>();
  ev.forEach((x) => x.tipo === 'BUSCA' && x.termo_busca && termos.set(x.termo_busca, (termos.get(x.termo_busca) ?? 0) + 1));
  const chamadosPeriodo = e.chamados.filter((c) => diaLocal(new Date(c.criado_em)) >= inicio && diaLocal(new Date(c.criado_em)) <= fim);
  const porTipoChamado = new Map<CategoriaChamado, number>();
  chamadosPeriodo.forEach((c) => porTipoChamado.set(c.categoria, (porTipoChamado.get(c.categoria) ?? 0) + 1));

  return {
    totais: {
      dispositivos: new Set(ev.map((x) => x.dispositivo_id)).size,
      buscas: contar(ev, (x) => x.tipo === 'BUSCA'),
      visualizacoes: contar(ev, (x) => x.tipo === 'VISUALIZACAO_PERFIL'),
      contatos: contar(ev, (x) => x.tipo === 'CONTATO_WHATSAPP'),
      prestadores_aprovados: contar(e.prestadores, (p) => p.status === 'APROVADO'),
      prestadores_pendentes: contar(e.prestadores, (p) => p.status === 'PENDENTE'),
      novos_prestadores: contar(e.prestadores, (p) => diaLocal(new Date(p.criado_em)) >= inicio),
      chamados_abertos: contar(e.chamados, (c) => c.status === 'ABERTO' || c.status === 'EM_ATENDIMENTO'),
    },
    por_categoria: e.categorias
      .map((c) => ({
        nome: c.nome,
        slug: c.slug,
        contatos: contar(ev, (x) => x.categoria_id === c.id && x.tipo === 'CONTATO_WHATSAPP'),
        visualizacoes: contar(ev, (x) => x.categoria_id === c.id && x.tipo === 'VISUALIZACAO_PERFIL'),
        buscas: contar(ev, (x) => x.categoria_id === c.id && (x.tipo === 'BUSCA' || x.tipo === 'FILTRO_CATEGORIA')),
        prestadores: contar(e.prestadores, (p) => p.categoria_id === c.id && p.status === 'APROVADO'),
      }))
      .sort((a, b) => b.contatos - a.contatos || b.visualizacoes - a.visualizacoes),
    termos: [...termos].map(([termo, total]) => ({ termo, total })).sort((a, b) => b.total - a.total).slice(0, 15),
    por_dia: dias.map((dia) => {
      const doDia = ev.filter((x) => x.dia === dia);
      return {
        dia,
        buscas: contar(doDia, (x) => x.tipo === 'BUSCA'),
        visualizacoes: contar(doDia, (x) => x.tipo === 'VISUALIZACAO_PERFIL'),
        contatos: contar(doDia, (x) => x.tipo === 'CONTATO_WHATSAPP'),
        dispositivos: new Set(doDia.map((x) => x.dispositivo_id)).size,
      };
    }),
    por_dia_semana: [0, 1, 2, 3, 4, 5, 6].map((s) => ({
      dia_semana: s,
      contatos: contar(ev, (x) => x.dow === s && x.tipo === 'CONTATO_WHATSAPP'),
      acessos: contar(ev, (x) => x.dow === s),
    })),
    por_hora: Array.from({ length: 24 }, (_, h) => ({ hora: h, acessos: contar(ev, (x) => x.hora === h) })),
    chamados_por_categoria: [...porTipoChamado].map(([categoria, total]) => ({ categoria, total })).sort((a, b) => b.total - a.total),
  };
}

// ---------------------------------------------------------------- Aprovações
export async function listarPrestadores(status: StatusModeracao): Promise<Prestador[]> {
  await espera();
  const lista = estado().prestadores.filter((p) => p.status === status);
  lista.sort((a, b) =>
    status === 'PENDENTE' ? a.atualizado_em.localeCompare(b.atualizado_em) : (b.moderado_em ?? '').localeCompare(a.moderado_em ?? ''),
  );
  return clonar(lista);
}

export async function contarPorStatus(): Promise<Record<StatusModeracao, number>> {
  const p = estado().prestadores;
  return {
    PENDENTE: contar(p, (x) => x.status === 'PENDENTE'),
    APROVADO: contar(p, (x) => x.status === 'APROVADO'),
    REJEITADO: contar(p, (x) => x.status === 'REJEITADO'),
    INATIVO: contar(p, (x) => x.status === 'INATIVO'),
  };
}

export async function historicoDoPrestador(id: string): Promise<Moderacao[]> {
  return clonar(estado().moderacoes.filter((m) => m.prestador_id === id).sort((a, b) => b.feito_em.localeCompare(a.feito_em)));
}

export async function moderar(id: string, status: StatusModeracao, motivo?: string): Promise<void> {
  await espera();
  const p = estado().prestadores.find((x) => x.id === id);
  if (!p) throw { message: 'Perfil não encontrado.', code: 'P0002' };
  if (status === 'REJEITADO' && !motivo?.trim()) throw { message: 'Informe o motivo da rejeição.', code: 'P0001' };
  const agora = new Date().toISOString();
  estado().moderacoes.push({ id: proximoId++, prestador_id: id, status_anterior: p.status, status_novo: status, motivo: status === 'REJEITADO' ? motivo!.trim() : null, feito_em: agora });
  p.status = status;
  p.motivo_rejeicao = status === 'REJEITADO' ? motivo!.trim() : null;
  p.moderado_em = agora;
}

export async function marcarVerificado(id: string, verificado: boolean): Promise<void> {
  await espera();
  const p = estado().prestadores.find((x) => x.id === id);
  if (p) p.verificado = verificado;
}

// ---------------------------------------------------------------- Documentos
const CORES_DOCUMENTO: Record<TipoDocumento, string> = { CERTIFICADO: '#0f5f73', GRADUACAO: '#6b3fa0', PORTFOLIO: '#c26a12', OUTRO: '#43545f' };

// Imagem de exemplo desenhada na hora (a demonstração não tem arquivos de verdade).
function imagemDeExemplo(titulo: string, tipo: TipoDocumento): string {
  const linhas = titulo.match(/.{1,26}(\s|$)/g)?.slice(0, 3) ?? [titulo];
  const texto = linhas.map((l, i) => `<text x="400" y="${300 + i * 44}" text-anchor="middle" font-size="34" font-family="Georgia, serif" fill="#0f1f2a">${l.trim()}</text>`).join('');
  const svg =
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 600"><rect width="800" height="600" fill="#fbf8ef"/>` +
    `<rect x="24" y="24" width="752" height="552" fill="none" stroke="${CORES_DOCUMENTO[tipo]}" stroke-width="6"/>` +
    `<text x="400" y="150" text-anchor="middle" font-size="44" font-family="Georgia, serif" font-weight="700" fill="${CORES_DOCUMENTO[tipo]}">${tipo === 'PORTFOLIO' ? 'PORTFÓLIO' : 'CERTIFICADO'}</text>` +
    `<text x="400" y="205" text-anchor="middle" font-size="22" font-family="Georgia, serif" fill="#5f7280">imagem de exemplo</text>${texto}</svg>`;
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
}

export async function listarDocumentos(status: StatusDocumento): Promise<Documento[]> {
  await espera();
  const lista = estado().documentos.filter((d) => d.status === status);
  lista.sort((a, b) => (status === 'PENDENTE' ? a.criado_em.localeCompare(b.criado_em) : (b.moderado_em ?? '').localeCompare(a.moderado_em ?? '')));
  return clonar(lista);
}

export async function contarDocumentos(): Promise<Record<StatusDocumento, number>> {
  const d = estado().documentos;
  return {
    PENDENTE: contar(d, (x) => x.status === 'PENDENTE'),
    APROVADO: contar(d, (x) => x.status === 'APROVADO'),
    REJEITADO: contar(d, (x) => x.status === 'REJEITADO'),
  };
}

export async function urlsDosDocumentos(caminhos: string[]): Promise<Record<string, string>> {
  const documentos = estado().documentos;
  return Object.fromEntries(
    caminhos.flatMap((c) => {
      const d = documentos.find((x) => x.arquivo_path === c);
      return d ? [[c, imagemDeExemplo(d.titulo, d.tipo)]] : [];
    }),
  );
}

export async function moderarDocumento(id: string, status: StatusDocumento, motivo?: string): Promise<void> {
  await espera();
  const d = estado().documentos.find((x) => x.id === id);
  if (!d) throw { message: 'Documento não encontrado.', code: 'P0002' };
  if (status === 'REJEITADO' && !motivo?.trim()) throw { message: 'Informe o motivo da recusa.', code: 'P0001' };
  d.status = status;
  d.motivo_rejeicao = status === 'REJEITADO' ? motivo!.trim() : null;
  d.moderado_em = new Date().toISOString();
}

// ---------------------------------------------------------------- Suporte
export async function listarChamados(status: StatusChamado[] | null): Promise<Chamado[]> {
  await espera();
  const lista = estado().chamados.filter((c) => !status || status.includes(c.status));
  return clonar(lista.sort((a, b) => b.atualizado_em.localeCompare(a.atualizado_em)));
}

export async function mensagensDoChamado(id: number): Promise<Mensagem[]> {
  return clonar(estado().mensagens.filter((m) => m.chamado_id === id));
}

export async function responder(id: number, texto: string): Promise<void> {
  await espera();
  const agora = new Date().toISOString();
  estado().mensagens.push({ id: proximoId++, chamado_id: id, autor: 'ADMIN', texto: texto.trim(), criado_em: agora });
  const c = estado().chamados.find((x) => x.id === id);
  if (c) {
    c.atualizado_em = agora;
    if (c.status === 'ABERTO') c.status = 'EM_ATENDIMENTO';
  }
}

export async function atualizarChamado(id: number, campos: Partial<Pick<Chamado, 'status' | 'prioridade'>>): Promise<void> {
  await espera();
  const c = estado().chamados.find((x) => x.id === id);
  if (!c) return;
  if (campos.status && campos.status !== c.status)
    c.resolvido_em = campos.status === 'RESOLVIDO' || campos.status === 'FECHADO' ? new Date().toISOString() : null;
  Object.assign(c, campos, { atualizado_em: new Date().toISOString() });
}

// ---------------------------------------------------------------- Serviços
export async function listarCategorias(): Promise<(Categoria & { prestadores: { count: number }[] })[]> {
  await espera();
  const e = estado();
  return clonar(
    [...e.categorias]
      .sort((a, b) => a.ordem - b.ordem || a.nome.localeCompare(b.nome))
      .map((c) => ({ ...c, prestadores: [{ count: contar(e.prestadores, (p) => p.categoria_id === c.id) }] })),
  );
}

export async function salvarCategoria(categoria: Partial<Categoria> & { nome: string }, slug: string): Promise<void> {
  await espera();
  const e = estado();
  if (e.categorias.some((c) => c.nome.toLowerCase() === categoria.nome.toLowerCase() && c.id !== categoria.id))
    throw { message: 'duplicate key' };
  const existente = e.categorias.find((c) => c.id === categoria.id);
  if (existente) Object.assign(existente, categoria);
  else e.categorias.push({ id: proximoId++, slug, icone: 'wrench', ordem: 100, ativo: true, ...categoria });
}

export async function listarServicos(categoriaId: number): Promise<Servico[]> {
  return clonar(estado().servicos.filter((s) => s.categoria_id === categoriaId).sort((a, b) => a.ordem - b.ordem));
}

export async function salvarServico(servico: Partial<Servico> & { categoria_id: number; nome: string }): Promise<void> {
  await espera();
  const e = estado();
  if (e.servicos.some((s) => s.categoria_id === servico.categoria_id && s.nome === servico.nome && s.id !== servico.id))
    throw { message: 'duplicate key' };
  const existente = e.servicos.find((s) => s.id === servico.id);
  if (existente) Object.assign(existente, servico);
  else e.servicos.push({ id: proximoId++, descricao: null, ativo: true, ordem: 100, ...servico });
}

export async function excluirServico(id: number): Promise<void> {
  await espera();
  const e = estado();
  e.servicos = e.servicos.filter((s) => s.id !== id);
}

// ---------------------------------------------------------------- Bairros
export async function listarLocalidades(): Promise<Localidade[]> {
  await espera();
  const e = estado();
  return clonar(
    [...e.localidades]
      .sort((a, b) => a.nome.localeCompare(b.nome))
      .map((l) => ({ ...l, prestadores: [{ count: contar(e.prestadores, (p) => p.localidade_id === l.id) }] })),
  );
}

export async function salvarLocalidade(localidade: Partial<LocalidadeDemo> & { nome: string }): Promise<void> {
  await espera();
  const e = estado();
  if (e.localidades.some((l) => l.nome.toLowerCase() === localidade.nome.toLowerCase() && l.id !== localidade.id))
    throw { message: 'duplicate key' };
  const existente = e.localidades.find((l) => l.id === localidade.id);
  if (existente) Object.assign(existente, localidade);
  else e.localidades.push({ id: proximoId++, tipo: 'BAIRRO', latitude: null, longitude: null, ativo: true, ...localidade });
}

// ---------------------------------------------------------------- Clientes
export async function listarDispositivos(inicio: string, fim: string): Promise<Dispositivo[]> {
  await espera();
  const grupos = new Map<string, EventoInterno[]>();
  estado()
    .eventos.filter((x) => x.dia >= inicio && x.dia <= fim)
    .forEach((x) => grupos.set(x.dispositivo_id, [...(grupos.get(x.dispositivo_id) ?? []), x]));
  return [...grupos]
    .map(([dispositivo_id, ev]) => {
      const datas = ev.map((x) => x.criado_em).sort();
      return {
        dispositivo_id,
        plataforma: ev[0].plataforma,
        primeiro_acesso: datas[0],
        ultimo_acesso: datas[datas.length - 1],
        eventos: ev.length,
        buscas: contar(ev, (x) => x.tipo === 'BUSCA'),
        visualizacoes: contar(ev, (x) => x.tipo === 'VISUALIZACAO_PERFIL'),
        contatos: contar(ev, (x) => x.tipo === 'CONTATO_WHATSAPP'),
      };
    })
    .sort((a, b) => b.ultimo_acesso.localeCompare(a.ultimo_acesso));
}

export async function eventosDoDispositivo(dispositivoId: string): Promise<Evento[]> {
  await espera();
  return clonar(
    estado()
      .eventos.filter((x) => x.dispositivo_id === dispositivoId)
      .sort((a, b) => b.criado_em.localeCompare(a.criado_em))
      .map(({ id, tipo, termo_busca, criado_em, categorias, prestadores }) => ({ id, tipo, termo_busca, criado_em, categorias, prestadores })),
  );
}
