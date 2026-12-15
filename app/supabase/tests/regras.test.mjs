import { PGlite } from '@electric-sql/pglite';
import { unaccent } from '@electric-sql/pglite/contrib/unaccent';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

// Roda as migrações num Postgres em memória (PGlite) e testa as regras de acesso.
// Uso: npm run test:db
const MIG = fileURLToPath(new URL('../migrations', import.meta.url));
const db = new PGlite({ extensions: { unaccent } });

const stubs = `
create schema extensions;
create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
grant usage on schema public, extensions to anon, authenticated, service_role;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub', '')::uuid $$;
grant usage on schema auth to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated, service_role;
create schema storage;
grant usage on schema storage to anon, authenticated;
create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text, name text);
alter table storage.objects enable row level security;
grant all on storage.objects to authenticated;
grant select on storage.objects to anon;
create function storage.foldername(name text) returns text[] language sql immutable as $$
  select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
grant execute on function storage.foldername(text) to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
`;
await db.exec(stubs);
for (const f of readdirSync(MIG).filter((n) => n.endsWith('.sql')).sort()) {
  await db.exec(readFileSync(`${MIG}/${f}`, 'utf8'));
  console.log('migração ok:', f);
}
// roda de novo os dados iniciais para provar que não duplicam
await db.exec(readFileSync(`${MIG}/20261208120100_dados_iniciais.sql`, 'utf8'));

const A = '11111111-1111-1111-1111-111111111111';
const B = '22222222-2222-2222-2222-222222222222';
const ADM = '33333333-3333-3333-3333-333333333333';
await db.exec(`insert into auth.users values ('${A}','a@x.com'),('${B}','b@x.com'),('${ADM}','adm@x.com');
               insert into public.admins (user_id) values ('${ADM}');`);

let falhas = 0;
async function como(papel, uid, sql, params = []) {
  const claims = uid ? JSON.stringify({ sub: uid, role: papel }) : JSON.stringify({ role: papel });
  await db.query(`select set_config('request.jwt.claims', $1, false)`, [claims]);
  await db.exec(`set role ${papel}`);
  try { return await db.query(sql, params); }
  finally { await db.exec('reset role'); await db.query(`select set_config('request.jwt.claims', '', false)`); }
}
async function ok(nome, fn, check) {
  try { const r = await fn(); const v = check ? check(r) : true;
    if (v === true) console.log('  PASSOU', nome); else { falhas++; console.log('  FALHOU', nome, JSON.stringify(v ?? r.rows)); } }
  catch (e) { falhas++; console.log('  FALHOU', nome, '->', e.message); }
}
async function erro(nome, fn, trecho) {
  try { const r = await fn(); falhas++; console.log('  FALHOU (devia dar erro)', nome, JSON.stringify(r.rows)); }
  catch (e) { if (!trecho || e.message.includes(trecho)) console.log('  PASSOU', nome, '->', e.message);
    else { falhas++; console.log('  FALHOU (erro diferente)', nome, '->', e.message); } }
}

const cat = (await db.query(`select id from public.categorias where slug='eletrica'`)).rows[0].id;
const loc = (await db.query(`select id from public.localidades where nome='Centro'`)).rows[0].id;
const inserir = (extra = '') => `insert into public.prestadores
  (nome_completo, nome_comercial, profissao, categoria_id, whatsapp, localidade_id, aceite_lgpd_versao, servicos ${extra ? ', ' + extra.split('=')[0] : ''})
  values ('José da Silva', 'Zé Elétrica', 'Eletricista', ${cat}, $1, ${loc}, $2, array['Instalação de tomadas'] ${extra ? ', ' + extra.split('=')[1] : ''})
  returning id, user_id, status, verificado, cadastrado_por_admin`;

console.log('\nTermo');
await ok('o termo vigente cita o endereço', () => db.query('select texto from public.termos_lgpd where versao = public.versao_termo_vigente()'), r => r.rows[0].texto.includes('endereço') || r.rows);

console.log('\nVisitante (anon)');
await ok('lê as 7 categorias', () => como('anon', null, 'select count(*)::int n from public.categorias'), r => r.rows[0].n === 7 || r.rows);
await ok('lê o termo vigente', () => como('anon', null, 'select public.versao_termo_vigente() v'), r => r.rows[0].v === '2026-12.1' || r.rows);
await erro('não lê a tabela prestadores', () => como('anon', null, 'select * from public.prestadores'), 'permission denied');
await erro('não lê consentimentos', () => como('anon', null, 'select * from public.consentimentos_lgpd'), 'permission denied');
await erro('não cadastra perfil sem login', () => como('anon', null, inserir(), ['5588999990000', '2026-12.1']), 'permission denied');
await erro('não modera', () => como('anon', null, `select public.moderar_prestador('${A}', 'APROVADO')`), 'permission denied');
await erro('não chama contexto_confiavel', () => como('anon', null, `select public.contexto_confiavel()`), 'permission denied');

console.log('\nPrestador A (auto-cadastro)');
let idA;
await ok('cadastra; tentativa de já entrar APROVADO/verificado é ignorada',
  async () => { const r = await como('authenticated', A, inserir("status, verificado=  'APROVADO', true"), ['5588999990000', '2026-12.1']); idA = r.rows[0]?.id; return r; },
  r => (r.rows[0].status === 'PENDENTE' && r.rows[0].verificado === false && r.rows[0].user_id === A && r.rows[0].cadastrado_por_admin === false) || r.rows);
await ok('o aceite da LGPD foi registrado', () => db.query(`select count(*)::int n from public.consentimentos_lgpd where prestador_id=$1 and user_id=$2 and termo_versao='2026-12.1'`, [idA, A]), r => r.rows[0].n === 1 || r.rows);
await ok('o histórico de moderação registrou a entrada', () => db.query(`select status_novo from public.moderacoes where prestador_id=$1`, [idA]), r => (r.rows.length === 1 && r.rows[0].status_novo === 'PENDENTE') || r.rows);
await erro('B não cadastra sem aceitar o termo vigente', () => como('authenticated', B, inserir(), ['5588999991111', '2020-01']), 'termo de consentimento');
await erro('não cadastra WhatsApp inválido', () => como('authenticated', B, inserir(), ['88999', '2026-12.1']), 'whatsapp');
await erro('não cadastra 2 perfis na mesma conta', () => como('authenticated', A, inserir(), ['5588999992222', '2026-12.1']), 'duplicate');
await erro('A não se aprova', () => como('authenticated', A, `update public.prestadores set status='APROVADO' where id=$1`, [idA]), 'Somente a equipe');
await ok('A não marca o próprio perfil como verificado', async () => { await como('authenticated', A, `update public.prestadores set verificado=true where id=$1`, [idA]); return db.query('select verificado from public.prestadores where id=$1', [idA]); }, r => r.rows[0].verificado === false || r.rows);
await erro('A não usa foto da pasta de outra pessoa', () => como('authenticated', A, `update public.prestadores set avatar_path=$2 where id=$1`, [idA, `${B}/x.jpg`]), 'sua pasta');
await ok('A vê o próprio perfil', () => como('authenticated', A, 'select count(*)::int n from public.prestadores'), r => r.rows[0].n === 1 || r.rows);
await ok('B não vê o perfil de A', () => como('authenticated', B, 'select count(*)::int n from public.prestadores'), r => r.rows[0].n === 0 || r.rows);
await ok('B não edita o perfil de A', () => como('authenticated', B, `update public.prestadores set sobre='hack' where id=$1`, [idA]), r => r.affectedRows === 0 || r);
await erro('A não grava consentimento à mão', () => como('authenticated', A, `insert into public.consentimentos_lgpd (termo_versao) values ('2026-12.1')`), 'permission denied');
await ok('perfil pendente não aparece no catálogo', () => como('anon', null, 'select * from public.buscar_prestadores()'), r => r.rows.length === 0 || r.rows);

console.log('\nAdministrador');
await ok('admin vê o perfil pendente', () => como('authenticated', ADM, `select count(*)::int n from public.prestadores where status='PENDENTE'`), r => r.rows[0].n === 1 || r.rows);
await erro('admin não rejeita sem motivo', () => como('authenticated', ADM, `select public.moderar_prestador($1, 'REJEITADO')`, [idA]), 'prestadores_rejeicao_chk');
await ok('admin rejeita com motivo', () => como('authenticated', ADM, `select public.moderar_prestador($1, 'REJEITADO', 'Foto ilegível')`, [idA]));
await ok('A vê o motivo da rejeição', () => como('authenticated', A, `select status, motivo_rejeicao from public.prestadores`), r => (r.rows[0].status === 'REJEITADO' && r.rows[0].motivo_rejeicao === 'Foto ilegível') || r.rows);
await ok('A corrige o perfil e ele volta para análise', () => como('authenticated', A, `update public.prestadores set sobre='Atendo todo o Centro' where id=$1 returning status, motivo_rejeicao`, [idA]), r => (r.rows[0].status === 'PENDENTE' && r.rows[0].motivo_rejeicao === null) || r.rows);
await ok('admin aprova e marca verificado', () => como('authenticated', ADM, `update public.prestadores set status='APROVADO', verificado=true where id=$1 returning moderado_por, moderado_em`, [idA]), r => (r.rows[0].moderado_por === ADM && r.rows[0].moderado_em) ? true : r.rows);
await ok('histórico tem 4 entradas', () => como('authenticated', ADM, `select string_agg(status_novo::text, '>' order by id) s from public.moderacoes where prestador_id=$1`, [idA]), r => r.rows[0].s === 'PENDENTE>REJEITADO>PENDENTE>APROVADO' || r.rows);
await erro('prestador não lê o histórico de moderação', () => como('authenticated', A, `select * from public.moderacoes`).then(r => { if (r.rows.length === 0) throw new Error('vazio (ok)'); return r; }), 'vazio');

console.log('\nCatálogo público');
await ok('aparece com distância em km (posição ~1,1 km ao norte do Centro)', () => como('anon', null, 'select * from public.buscar_prestadores(-6.0817, -39.4500)'),
  r => (r.rows.length === 1 && Number(r.rows[0].distancia_km) === 1.1 && r.rows[0].nome_exibicao === 'Zé Elétrica' && r.rows[0].bairro === 'Centro') || r.rows);
await ok('sem localização a distância vem vazia', () => como('anon', null, 'select distancia_km from public.buscar_prestadores()'), r => r.rows[0].distancia_km === null || r.rows);
await ok('busca ignora acento e maiúscula ("ELETRICA")', () => como('anon', null, `select count(*)::int n from public.buscar_prestadores(p_busca => 'ELETRICA')`), r => r.rows[0].n === 1 || r.rows);
await ok('busca por serviço ("tomada")', () => como('anon', null, `select count(*)::int n from public.buscar_prestadores(p_busca => 'tomada')`), r => r.rows[0].n === 1 || r.rows);
await ok('busca por "%" não vira curinga', () => como('anon', null, `select count(*)::int n from public.buscar_prestadores(p_busca => '%')`), r => r.rows[0].n === 0 || r.rows);
await ok('filtro por outra categoria', () => como('anon', null, `select count(*)::int n from public.buscar_prestadores(p_categoria => 'digital')`), r => r.rows[0].n === 0 || r.rows);
await ok('resultado não expõe nome completo, CPF nem coordenadas', () => como('anon', null, 'select * from public.obter_prestador($1)', [idA]),
  r => { const k = Object.keys(r.rows[0]); return (!k.includes('nome_completo') && !k.includes('cpf_cnpj') && !k.includes('latitude') && r.rows[0].whatsapp === '5588999990000') || k; });

console.log('\nPausar e reativar');
await ok('A pausa o perfil', () => como('authenticated', A, `update public.prestadores set status='INATIVO' where id=$1 returning status`, [idA]), r => r.rows[0].status === 'INATIVO' || r.rows);
await ok('perfil pausado sai do catálogo', () => como('anon', null, 'select count(*)::int n from public.buscar_prestadores()'), r => r.rows[0].n === 0 || r.rows);
await ok('A reativa e volta para análise', () => como('authenticated', A, `update public.prestadores set status='PENDENTE' where id=$1 returning status`, [idA]), r => r.rows[0].status === 'PENDENTE' || r.rows);

console.log('\nFotos (storage)');
await ok('A envia foto na própria pasta', () => como('authenticated', A, `insert into storage.objects (bucket_id, name) values ('avatares', $1)`, [`${A}/foto.jpg`]));
await erro('A não envia foto na pasta de B', () => como('authenticated', A, `insert into storage.objects (bucket_id, name) values ('avatares', $1)`, [`${B}/foto.jpg`]), 'row-level security');
await ok('A lê a própria foto (necessário para apagar)', () => como('authenticated', A, `select count(*)::int n from storage.objects where bucket_id='avatares'`), r => r.rows[0].n === 1 || r.rows);
await ok('B não vê nem apaga a foto de A', () => como('authenticated', B, `delete from storage.objects where bucket_id='avatares' returning name`), r => r.rows.length === 0 || r.rows);
await ok('A apaga a própria foto', () => como('authenticated', A, `delete from storage.objects where bucket_id='avatares' returning name`), r => r.rows.length === 1 || r.rows);

console.log('\nOnboarding assistido');
await ok('admin cadastra alguém sem conta já aprovado', () => como('authenticated', ADM, inserir("status=  'APROVADO'"), ['5588999993333', '2026-12.1']),
  r => (r.rows[0].status === 'APROVADO' && r.rows[0].user_id === null && r.rows[0].cadastrado_por_admin === true) || r.rows);
await ok('o consentimento registra o admin que cadastrou', () => db.query(`select registrado_por from public.consentimentos_lgpd order by id desc limit 1`), r => r.rows[0].registrado_por === ADM || r.rows);

console.log('\nEventos de uso (cliente anônimo)');
const DEV = '44444444-4444-4444-4444-444444444444';
await como('authenticated', ADM, `select public.moderar_prestador($1, 'APROVADO')`, [idA]);
await ok('evento de perfil não aprovado não guarda o prestador', async () => {
  await db.query(`update public.prestadores set status='INATIVO' where id=$1`, [idA]);
  await como('anon', null, `select public.registrar_evento('VISUALIZACAO_PERFIL', $1, null, null, $2)`, ['66666666-6666-6666-6666-666666666666', idA]);
  await como('authenticated', ADM, `select public.moderar_prestador($1, 'APROVADO')`, [idA]);
  return db.query(`select prestador_id from public.eventos_app order by id desc limit 1`);
}, r => r.rows[0].prestador_id === null || r.rows);
await ok('visitante registra busca, visualização e contato', async () => {
  await como('anon', null, `select public.registrar_evento('BUSCA', $1, 'android', null, null, '  Vazamento NA pia ')`, [DEV]);
  await como('anon', null, `select public.registrar_evento('VISUALIZACAO_PERFIL', $1, 'android', null, $2)`, [DEV, idA]);
  return como('anon', null, `select public.registrar_evento('CONTATO_WHATSAPP', $1, 'ios', null, $2)`, [DEV, idA]);
});
await ok('contato herda a categoria do prestador e o termo é normalizado', () => db.query(`select tipo::text, categoria_id, termo_busca, plataforma from public.eventos_app where dispositivo_id=$1 order by id`, [DEV]),
  r => (r.rows[0].termo_busca === 'vazamento na pia' && r.rows[2].categoria_id === cat && r.rows[2].plataforma === 'ios') || r.rows);
await ok('plataforma inválida vira vazia', async () => { await como('anon', null, `select public.registrar_evento('ABERTURA_APP', $1, 'windows')`, [DEV]); return db.query(`select plataforma from public.eventos_app order by id desc limit 1`); }, r => r.rows[0].plataforma === null || r.rows);
await erro('visitante não lê os eventos', () => como('anon', null, 'select * from public.eventos_app'), 'permission denied');
await ok('prestador não lê os eventos', () => como('authenticated', A, 'select count(*)::int n from public.eventos_app'), r => r.rows[0].n === 0 || r.rows);
await ok('limite de 300 eventos por hora por aparelho', async () => {
  const D2 = '55555555-5555-5555-5555-555555555555';
  for (let i = 0; i < 305; i++) await como('anon', null, `select public.registrar_evento('ABERTURA_APP', $1)`, [D2]);
  return db.query(`select count(*)::int n from public.eventos_app where dispositivo_id=$1`, [D2]);
}, r => r.rows[0].n === 300 || r.rows);

console.log('\nSuporte');
let chamado;
await ok('visitante abre chamado (denúncia) sem login', async () => {
  const r = await como('anon', null, `select public.abrir_chamado('DENUNCIA', 'Perfil falso', 'Esse número não é dele', null, null, $1, $2) id`, [DEV, idA]);
  chamado = r.rows[0].id; return r;
}, r => r.rows[0].id > 0 || r.rows);
await ok('o chamado guarda o perfil denunciado e a 1ª mensagem', () => db.query(`select c.origem, c.prestador_id, (select count(*)::int from public.mensagens_suporte m where m.chamado_id=c.id) n from public.chamados_suporte c where id=$1`, [chamado]),
  r => (r.rows[0].origem === 'CLIENTE' && r.rows[0].prestador_id === idA && r.rows[0].n === 1) || r.rows);
await erro('visitante sem aparelho não abre chamado', () => como('anon', null, `select public.abrir_chamado('DUVIDA', 'Oi', 'teste')`), 'aparelho');
let chamadoA;
await ok('prestador abre chamado e ele sai como PRESTADOR', async () => {
  const r = await como('authenticated', A, `select public.abrir_chamado('CADASTRO', 'Não consigo mudar a foto', 'Dá erro ao enviar')  id`);
  chamadoA = r.rows[0].id;
  return db.query('select origem, user_id from public.chamados_suporte where id=$1', [chamadoA]);
}, r => (r.rows[0].origem === 'PRESTADOR' && r.rows[0].user_id === A) || r.rows);
await ok('prestador vê só o próprio chamado', () => como('authenticated', A, 'select id from public.chamados_suporte'), r => (r.rows.length === 1 && r.rows[0].id === chamadoA) || r.rows);
await ok('B não vê chamados de outros', () => como('authenticated', B, 'select count(*)::int n from public.chamados_suporte'), r => r.rows[0].n === 0 || r.rows);
await ok('admin responde; chamado vai para EM_ATENDIMENTO com responsável', async () => {
  await como('authenticated', ADM, `insert into public.mensagens_suporte (chamado_id, autor, texto) values ($1, 'USUARIO', 'Pode tentar de novo?')`, [chamadoA]);
  return db.query(`select c.status, c.responsavel_id, (select autor from public.mensagens_suporte where chamado_id=c.id order by id desc limit 1) autor from public.chamados_suporte c where id=$1`, [chamadoA]);
}, r => (r.rows[0].status === 'EM_ATENDIMENTO' && r.rows[0].responsavel_id === ADM && r.rows[0].autor === 'ADMIN') || r.rows);
await ok('prestador não consegue se passar por ADMIN na resposta', async () => {
  await como('authenticated', A, `insert into public.mensagens_suporte (chamado_id, autor, texto) values ($1, 'ADMIN', 'Resolvido!')`, [chamadoA]);
  return db.query(`select autor from public.mensagens_suporte where chamado_id=$1 order by id desc limit 1`, [chamadoA]);
}, r => r.rows[0].autor === 'USUARIO' || r.rows);
await ok('prestador não muda o status do chamado', () => como('authenticated', A, `update public.chamados_suporte set status='FECHADO' where id=$1`, [chamadoA]), r => r.affectedRows === 0 || r);
await ok('admin resolve e a data de resolução é gravada', () => como('authenticated', ADM, `update public.chamados_suporte set status='RESOLVIDO' where id=$1 returning resolvido_em`, [chamadoA]), r => !!r.rows[0].resolvido_em || r.rows);
await erro('B não escreve no chamado de A', () => como('authenticated', B, `insert into public.mensagens_suporte (chamado_id, autor, texto) values ($1, 'USUARIO', 'oi')`, [chamadoA]), 'row-level security');

console.log('\nServiços');
await ok('visitante lê serviços ativos', () => como('anon', null, 'select count(*)::int n from public.servicos'), r => r.rows[0].n === 18 || r.rows);
await erro('prestador não cria serviço', () => como('authenticated', A, `insert into public.servicos (categoria_id, nome) values (${cat}, 'Hack')`), 'row-level security');
await ok('admin cria e desativa serviço', async () => {
  await como('authenticated', ADM, `insert into public.servicos (categoria_id, nome) values (${cat}, 'Energia solar')`);
  await como('authenticated', ADM, `update public.servicos set ativo=false where nome='Energia solar'`);
  return como('anon', null, `select count(*)::int n from public.servicos where nome='Energia solar'`);
}, r => r.rows[0].n === 0 || r.rows);

console.log('\nDashboard');
await erro('visitante não vê o painel', () => como('anon', null, `select public.painel_resumo(current_date - 7, current_date)`), 'permission denied');
await erro('prestador não vê o painel', () => como('authenticated', A, `select public.painel_resumo(current_date - 7, current_date)`), 'Apenas administradores');
await ok('admin vê o resumo com contato contado na categoria Elétrica', () => como('authenticated', ADM, `select public.painel_resumo(current_date - 7, current_date + 1) r`),
  r => { const x = r.rows[0].r; const el = x.por_categoria.find((c) => c.slug === 'eletrica');
    return (x.totais.contatos === 1 && el.contatos === 1 && x.termos[0].termo === 'vazamento na pia' && x.por_dia.length === 9 && x.por_dia_semana.length === 7 && x.por_hora.length === 24 && x.chamados_por_categoria.length === 2) || x; });
await erro('período maior que 1 ano é recusado', () => como('authenticated', ADM, `select public.painel_resumo(current_date - 400, current_date)`), '1 ano');
await ok('admin lista aparelhos', () => como('authenticated', ADM, `select * from public.painel_dispositivos(current_date - 1, current_date + 1)`), r => (r.rows.length === 3 && r.rows.some((d) => d.dispositivo_id === DEV && Number(d.contatos) === 1)) || r.rows);

console.log('\nApp Flutter (endereço e mapa)');
const distM = (a, b, c, d) => Math.hypot((c - a) * 111320, (d - b) * 111320 * Math.cos(a * Math.PI / 180));
await ok('os 8 bairros do app existem', () => como('anon', null, 'select count(*)::int n from public.localidades'), r => r.rows[0].n === 8 || r.rows);
await ok('mudar posição, endereço e opção do mapa não tira o perfil do ar', async () => {
  await db.query(`update public.prestadores set status='APROVADO' where id=$1`, [idA]);
  return como('authenticated', A, `update public.prestadores set latitude=-6.1000, longitude=-39.4600, mostrar_no_mapa=true, endereco='Rua X, 10' where id=$1 returning status`, [idA]);
}, r => r.rows[0]?.status === 'APROVADO' || r.rows);
await ok('mapa devolve posição deslocada (40 a 150 m), nunca a real', () => como('anon', null, 'select * from public.buscar_prestadores_no_mapa() where id=$1', [idA]),
  r => { const m = distM(-6.1, -39.46, r.rows[0].latitude, r.rows[0].longitude); return (m >= 39 && m <= 151) || m; });
await ok('sem a opção ligada, o ponto fica perto do centro do bairro', async () => {
  await como('authenticated', A, `update public.prestadores set mostrar_no_mapa=false where id=$1`, [idA]);
  return como('anon', null, 'select * from public.buscar_prestadores_no_mapa() where id=$1', [idA]);
}, r => { const m = distM(-6.0917, -39.45, r.rows[0].latitude, r.rows[0].longitude); return (m >= 39 && m <= 151) || m; });
await ok('a busca pública não devolve endereço nem coordenadas', () => como('anon', null, 'select * from public.obter_prestador($1)', [idA]),
  r => !Object.keys(r.rows[0]).some((k) => ['endereco', 'latitude', 'longitude', 'cpf_cnpj', 'nome_completo'].includes(k)) || Object.keys(r.rows[0]));
await ok('perfil pendente não aparece no mapa', async () => {
  await db.query(`update public.prestadores set status='PENDENTE' where id=$1`, [idA]);
  return como('anon', null, 'select * from public.buscar_prestadores_no_mapa() where id=$1', [idA]);
}, r => r.rows.length === 0 || r.rows);

console.log('\nDocumentos e portfólio (até 5 por perfil, com aprovação)');
await db.query(`update public.prestadores set status='APROVADO' where id=$1`, [idA]);
const novoDoc = (path, tipo = 'CERTIFICADO', extra = '') => `insert into public.documentos_prestador (prestador_id, tipo, titulo, arquivo_path ${extra ? ', ' + extra.split('=')[0] : ''})
  values ('${idA}', '${tipo}', 'Curso NR-10', '${path}' ${extra ? ', ' + extra.split('=')[1] : ''}) returning id, status, moderado_por`;
let d1;
await ok('A envia um certificado; tentativa de já entrar APROVADO é ignorada', async () => {
  const r = await como('authenticated', A, novoDoc(`${A}/d1.jpg`, 'CERTIFICADO', "status=  'APROVADO'")); d1 = r.rows[0]?.id; return r;
}, r => (r.rows[0].status === 'PENDENTE' && r.rows[0].moderado_por === null) || r.rows);
await erro('A não aponta para arquivo da pasta de B', () => como('authenticated', A, novoDoc(`${B}/x.jpg`)), 'sua pasta');
await erro('B não cria documento no perfil de A', () => como('authenticated', B, novoDoc(`${B}/x.jpg`)), 'row-level security');
await erro('visitante não lê a tabela de documentos', () => como('anon', null, 'select * from public.documentos_prestador'), 'permission denied');
await erro('visitante não envia documento', () => como('anon', null, novoDoc('x/y.jpg')), 'permission denied');
await ok('item em análise não aparece para o cliente', () => como('anon', null, 'select * from public.documentos_do_prestador($1)', [idA]), r => r.rows.length === 0 || r.rows);
await ok('B não vê os documentos de A', () => como('authenticated', B, 'select count(*)::int n from public.documentos_prestador'), r => r.rows[0].n === 0 || r.rows);
await ok('A vê o próprio item em análise', () => como('authenticated', A, 'select count(*)::int n from public.documentos_prestador'), r => r.rows[0].n === 1 || r.rows);
await ok('A não aprova o próprio documento', async () => { await como('authenticated', A, `update public.documentos_prestador set status='APROVADO' where id=$1`, [d1]);
  return db.query('select status from public.documentos_prestador where id=$1', [d1]); }, r => r.rows[0].status === 'PENDENTE' || r.rows);
await erro('A não chama a moderação', () => como('authenticated', A, `select public.moderar_documento($1, 'APROVADO')`, [d1]), 'Apenas administradores');
await erro('visitante não chama a moderação', () => como('anon', null, `select public.moderar_documento($1, 'APROVADO')`, [d1]), 'permission denied');
await ok('A chega a 5 itens', async () => { for (let i = 2; i <= 5; i++) await como('authenticated', A, novoDoc(`${A}/d${i}.jpg`, ['PORTFOLIO', 'GRADUACAO', 'OUTRO', 'PORTFOLIO'][i - 2]));
  return db.query('select count(*)::int n from public.documentos_prestador where prestador_id=$1', [idA]); }, r => r.rows[0].n === 5 || r.rows);
await erro('o 6º item é recusado', () => como('authenticated', A, novoDoc(`${A}/d6.jpg`)), 'até 5 itens');
await erro('nem o admin passa de 5 por perfil', () => como('authenticated', ADM, novoDoc('demo/d6.jpg')), 'até 5 itens');
await erro('admin não recusa sem motivo', () => como('authenticated', ADM, `select public.moderar_documento($1, 'REJEITADO')`, [d1]), 'documentos_rejeicao_chk');
await ok('admin aprova o certificado', () => como('authenticated', ADM, `select public.moderar_documento($1, 'APROVADO')`, [d1]));
await ok('o cliente vê só o aprovado, sem dados de moderação', () => como('anon', null, 'select * from public.documentos_do_prestador($1)', [idA]),
  r => (r.rows.length === 1 && r.rows[0].id === d1 && r.rows[0].titulo === 'Curso NR-10' && !('status' in r.rows[0]) && !('moderado_por' in r.rows[0])) || r.rows);
await ok('a aprovação registra quem e quando', () => db.query('select moderado_por, moderado_em from public.documentos_prestador where id=$1', [d1]), r => (r.rows[0].moderado_por === ADM && r.rows[0].moderado_em) ? true : r.rows);
await ok('admin recusa outro item com motivo; A lê o motivo', async () => {
  const id = (await db.query(`select id from public.documentos_prestador where arquivo_path=$1`, [`${A}/d2.jpg`])).rows[0].id;
  await como('authenticated', ADM, `select public.moderar_documento($1, 'REJEITADO', 'Imagem desfocada')`, [id]);
  return como('authenticated', A, 'select status, motivo_rejeicao from public.documentos_prestador where id=$1', [id]);
}, r => (r.rows[0].status === 'REJEITADO' && r.rows[0].motivo_rejeicao === 'Imagem desfocada') || r.rows);
await ok('reaprovar limpa o motivo', async () => {
  const id = (await db.query(`select id from public.documentos_prestador where arquivo_path=$1`, [`${A}/d2.jpg`])).rows[0].id;
  await como('authenticated', ADM, `select public.moderar_documento($1, 'APROVADO')`, [id]);
  return db.query('select status, motivo_rejeicao from public.documentos_prestador where id=$1', [id]);
}, r => (r.rows[0].status === 'APROVADO' && r.rows[0].motivo_rejeicao === null) || r.rows);
await ok('A apaga um item e libera um espaço', async () => {
  await como('authenticated', A, `delete from public.documentos_prestador where arquivo_path=$1`, [`${A}/d5.jpg`]);
  return como('authenticated', A, novoDoc(`${A}/d7.jpg`));
}, r => r.rows[0].status === 'PENDENTE' || r.rows);
await ok('B não apaga documento de A', () => como('authenticated', B, `delete from public.documentos_prestador where id=$1 returning id`, [d1]), r => r.rows.length === 0 || r.rows);
await ok('perfil pausado esconde os documentos do cliente', async () => {
  await db.query(`update public.prestadores set status='INATIVO' where id=$1`, [idA]);
  const r = await como('anon', null, 'select count(*)::int n from public.documentos_do_prestador($1)', [idA]);
  await db.query(`update public.prestadores set status='APROVADO' where id=$1`, [idA]); return r;
}, r => r.rows[0].n === 0 || r.rows);
await ok('admin cadastra item já aprovado em perfil sem conta (portfólio de demonstração)', async () => {
  const sem = (await db.query(`select id from public.prestadores where user_id is null limit 1`)).rows[0].id;
  return db.query(`insert into public.documentos_prestador (prestador_id, tipo, titulo, arquivo_path, status) values ($1, 'PORTFOLIO', 'Logotipo', 'demo/logo.jpg', 'APROVADO') returning status, moderado_por`, [sem]);
}, r => r.rows[0].status === 'APROVADO' || r.rows);
await erro('o mesmo arquivo não vale para dois itens', async () => {
  const sem = (await db.query(`select id from public.prestadores where user_id is null limit 1`)).rows[0].id;
  return db.query(`insert into public.documentos_prestador (prestador_id, tipo, titulo, arquivo_path) values ($1, 'OUTRO', 'Repetido', 'demo/logo.jpg')`, [sem]);
}, 'documentos_arquivo_unico');
await ok('excluir o perfil leva os documentos junto', async () => {
  await db.query(`insert into public.prestadores (nome_completo, nome_comercial, profissao, categoria_id, whatsapp, localidade_id, aceite_lgpd_versao, servicos, status)
    values ('Tmp', 'Tmp', 'Tmp', ${cat}, '5588999997777', ${loc}, '2026-12.1', array['x'], 'APROVADO')`);
  const t = (await db.query(`select id from public.prestadores where nome_completo='Tmp'`)).rows[0].id;
  await db.query(`insert into public.documentos_prestador (prestador_id, tipo, titulo, arquivo_path) values ($1, 'OUTRO', 'Tmp', 'demo/tmp.jpg')`, [t]);
  await db.query('delete from public.prestadores where id=$1', [t]);
  return db.query(`select count(*)::int n from public.documentos_prestador where arquivo_path='demo/tmp.jpg'`);
}, r => r.rows[0].n === 0 || r.rows);

console.log('\nDocumentos (storage)');
await ok('o bucket é privado, de 3 MB e só aceita imagens', () => db.query(`select public, file_size_limit, allowed_mime_types from storage.buckets where id='documentos'`),
  r => (r.rows[0].public === false && Number(r.rows[0].file_size_limit) === 3145728 && r.rows[0].allowed_mime_types.join() === 'image/jpeg,image/png,image/webp') || r.rows);
const up = (uid, nome) => como('authenticated', uid, `insert into storage.objects (bucket_id, name) values ('documentos', $1)`, [nome]);
await ok('A envia arquivo na própria pasta', () => up(A, `${A}/d1.jpg`));
await erro('A não envia arquivo na pasta de B', () => up(A, `${B}/d1.jpg`), 'row-level security');
await ok('A envia mais arquivos até o limite de 8 na pasta', async () => { for (let i = 2; i <= 8; i++) await up(A, `${A}/d${i}.jpg`); return db.query(`select count(*)::int n from storage.objects where bucket_id='documentos'`); }, r => r.rows[0].n === 8 || r.rows);
await erro('o 9º arquivo na pasta é recusado', () => up(A, `${A}/d9.jpg`), 'row-level security');
await ok('B ainda consegue enviar na própria pasta', () => up(B, `${B}/b1.jpg`));
await ok('B vê só os arquivos já aprovados de A, nunca os em análise', () => como('authenticated', B, `select string_agg(name, ',' order by name) s from storage.objects where bucket_id='documentos' and name like '${A}/%'`), r => r.rows[0].s === `${A}/d1.jpg,${A}/d2.jpg` || r.rows);
await ok('visitante só vê o arquivo do item aprovado (d1 e d2)', () => como('anon', null, `select string_agg(name, ',' order by name) s from storage.objects where bucket_id='documentos'`),
  r => r.rows[0].s === `${A}/d1.jpg,${A}/d2.jpg` || r.rows);
await ok('B não apaga arquivo de A', () => como('authenticated', B, `delete from storage.objects where bucket_id='documentos' and name=$1 returning name`, [`${A}/d1.jpg`]), r => r.rows.length === 0 || r.rows);
await ok('A apaga o próprio arquivo', () => como('authenticated', A, `delete from storage.objects where bucket_id='documentos' and name=$1 returning name`, [`${A}/d8.jpg`]), r => r.rows.length === 1 || r.rows);
await ok('admin lê e apaga qualquer arquivo', async () => {
  const n = (await como('authenticated', ADM, `select count(*)::int n from storage.objects where bucket_id='documentos'`)).rows[0].n;
  const d = await como('authenticated', ADM, `delete from storage.objects where bucket_id='documentos' and name=$1 returning name`, [`${B}/b1.jpg`]);
  return n === 8 && d.rows.length === 1 ? { ok: true } : { n, d: d.rows };
}, r => r.ok === true || r);
await ok('o bucket de fotos continua independente', () => como('authenticated', A, `insert into storage.objects (bucket_id, name) values ('avatares', $1)`, [`${A}/nova.jpg`]));

console.log('\nDados de demonstração (profissionais e portfólio)');
const DEMO = fileURLToPath(new URL('..', import.meta.url));
await ok('os 24 profissionais fictícios entram', async () => { await db.exec(readFileSync(`${DEMO}/profissionais_demo.sql`, 'utf8')); return db.query(`select count(*)::int n from public.prestadores where nome_completo like '[DEMO]%'`); }, r => r.rows[0].n === 24 || r.rows);
await erro('o portfólio de demonstração avisa se o perfil não existe', async () => {
  await db.exec(`delete from public.prestadores where nome_comercial='AP Design e Social Media'`);
  try { return await db.exec(readFileSync(`${DEMO}/portfolio_demo.sql`, 'utf8')); } finally { await db.exec(readFileSync(`${DEMO}/profissionais_demo.sql`, 'utf8')); }
}, 'profissionais_demo.sql');
await ok('o portfólio de demonstração cria 5 itens (4 aprovados e 1 em análise)', async () => {
  await db.exec(readFileSync(`${DEMO}/portfolio_demo.sql`, 'utf8'));
  await db.exec(readFileSync(`${DEMO}/portfolio_demo.sql`, 'utf8')); // rodar de novo não duplica
  return db.query(`select count(*)::int n, count(*) filter (where d.status = 'APROVADO')::int aprovados, count(*) filter (where d.status = 'PENDENTE')::int pendentes from public.documentos_prestador d join public.prestadores p on p.id = d.prestador_id where p.nome_comercial='AP Design e Social Media'`);
}, r => (r.rows[0].n === 5 && r.rows[0].aprovados === 4 && r.rows[0].pendentes === 1) || r.rows);
let apId;
await ok('o cliente vê os 4 aprovados do perfil, na ordem do envio', async () => {
  apId = (await db.query(`select id from public.prestadores where nome_comercial='AP Design e Social Media'`)).rows[0].id;
  return como('anon', null, 'select tipo::text, titulo from public.documentos_do_prestador($1)', [apId]);
}, r => (r.rows.length === 4 && r.rows.filter((d) => d.tipo === 'PORTFOLIO').length === 3 && r.rows.some((d) => d.tipo === 'CERTIFICADO') && !r.rows.some((d) => d.tipo === 'GRADUACAO')) || r.rows);
await ok('o arquivo de um item aprovado abre para o visitante e o da graduação (em análise) não', async () => {
  await db.exec(`insert into storage.objects (bucket_id, name) values ('documentos', 'demo/ap-design-4-certificado-design-grafico.jpg'), ('documentos', 'demo/ap-design-5-diploma-design-grafico.jpg')`);
  return como('anon', null, `select string_agg(name, ',' order by name) s from storage.objects where bucket_id='documentos' and name like 'demo/%'`);
}, r => r.rows[0].s === 'demo/ap-design-4-certificado-design-grafico.jpg' || r.rows);
await ok('depois que o admin aprova a graduação, o quinto item aparece', async () => {
  const g = (await db.query(`select id from public.documentos_prestador where tipo='GRADUACAO' and prestador_id=$1`, [apId])).rows[0].id;
  await como('authenticated', ADM, `select public.moderar_documento($1, 'APROVADO')`, [g]);
  return como('anon', null, 'select count(*)::int n from public.documentos_do_prestador($1)', [apId]);
}, r => r.rows[0].n === 5 || r.rows);

console.log(falhas ? `\n${falhas} FALHA(S)` : '\nTodos os testes passaram.');
process.exit(falhas ? 1 : 0);
