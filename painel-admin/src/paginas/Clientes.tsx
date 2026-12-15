import { useEffect, useMemo, useState } from 'react';
import { eventosDoDispositivo, listarDispositivos } from '../api/admin';
import { ROTULO_EVENTO, type Dispositivo, type Evento } from '../api/tipos';
import { Cabecalho, Estado, Periodo } from '../componentes/Comuns';
import { dataHora, diasAtrasISO, hojeISO, numero, relativo } from '../lib/formatos';
import { mensagemDeErro } from '../lib/supabase';

const PLATAFORMA = { android: 'Android', ios: 'iPhone', web: 'Navegador' } as const;

export default function Clientes() {
  const [dias, setDias] = useState(30);
  const [lista, setLista] = useState<Dispositivo[] | null>(null);
  const [erro, setErro] = useState<string | null>(null);
  const [aberto, setAberto] = useState<string | null>(null);

  useEffect(() => {
    let ativo = true;
    setLista(null);
    setErro(null);
    const inicio = diasAtrasISO(dias - 1);
    listarDispositivos(inicio, hojeISO())
      .then((d) => ativo && setLista(d))
      .catch((e) => ativo && setErro(mensagemDeErro(e, 'Não foi possível carregar os clientes.')));
    return () => {
      ativo = false;
    };
  }, [dias]);

  const resumo = useMemo(() => {
    if (!lista) return null;
    const inicio = diasAtrasISO(dias - 1);
    return {
      total: lista.length,
      novos: lista.filter((d) => d.primeiro_acesso.slice(0, 10) >= inicio).length,
      contataram: lista.filter((d) => d.contatos > 0).length,
      recorrentes: lista.filter((d) => new Date(d.ultimo_acesso).getTime() - new Date(d.primeiro_acesso).getTime() > 86400000).length,
      plataformas: (['android', 'ios', 'web'] as const).map((p) => ({ p, n: lista.filter((d) => d.plataforma === p).length })),
    };
  }, [lista, dias]);

  return (
    <>
      <Cabecalho
        titulo="Clientes"
        descricao="Clientes usam o app sem conta. Cada linha é um aparelho anônimo: não há nome, telefone nem localização."
        acoes={<Periodo valor={dias} onChange={setDias} />}
      />
      <Estado carregando={!lista && !erro} erro={erro}>
        {resumo ? (
          <section className="indicadores">
            <div className="cartao indicador">
              <span className="indicador-rotulo">Aparelhos ativos</span>
              <strong className="indicador-valor">{numero(resumo.total)}</strong>
            </div>
            <div className="cartao indicador">
              <span className="indicador-rotulo">Voltaram em outro dia</span>
              <strong className="indicador-valor">{numero(resumo.recorrentes)}</strong>
            </div>
            <div className="cartao indicador">
              <span className="indicador-rotulo">Chamaram algum prestador</span>
              <strong className="indicador-valor">{numero(resumo.contataram)}</strong>
              <span className="texto-suave indicador-extra">
                {resumo.total ? Math.round((resumo.contataram / resumo.total) * 100) : 0}% dos aparelhos
              </span>
            </div>
            <div className="cartao indicador">
              <span className="indicador-rotulo">Plataformas</span>
              <span className="indicador-lista">
                {resumo.plataformas.map(({ p, n }) => (
                  <span key={p}>
                    {PLATAFORMA[p]}: <strong>{numero(n)}</strong>
                  </span>
                ))}
              </span>
            </div>
          </section>
        ) : null}

        {lista && !lista.length ? <div className="estado texto-suave">Nenhum uso registrado no período.</div> : null}
        {lista?.length ? (
          <div className="cartao tabela-rolagem">
            <table className="tabela">
              <thead>
                <tr>
                  <th>Aparelho</th>
                  <th>Plataforma</th>
                  <th>Primeiro acesso</th>
                  <th>Último acesso</th>
                  <th className="numero">Buscas</th>
                  <th className="numero">Perfis vistos</th>
                  <th className="numero">Contatos</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {lista.map((d) => (
                  <Linha key={d.dispositivo_id} dispositivo={d} aberto={aberto === d.dispositivo_id} alternar={() => setAberto(aberto === d.dispositivo_id ? null : d.dispositivo_id)} />
                ))}
              </tbody>
            </table>
          </div>
        ) : null}
      </Estado>
    </>
  );
}

function Linha({ dispositivo: d, aberto, alternar }: { dispositivo: Dispositivo; aberto: boolean; alternar: () => void }) {
  return (
    <>
      <tr className={aberto ? 'linha-aberta' : ''}>
        <td>
          <code>{d.dispositivo_id.slice(0, 8)}</code>
        </td>
        <td>{d.plataforma ? PLATAFORMA[d.plataforma] : '—'}</td>
        <td>{dataHora(d.primeiro_acesso)}</td>
        <td title={dataHora(d.ultimo_acesso)}>{relativo(d.ultimo_acesso)}</td>
        <td className="numero">{numero(d.buscas)}</td>
        <td className="numero">{numero(d.visualizacoes)}</td>
        <td className="numero">{numero(d.contatos)}</td>
        <td>
          <button className="link" onClick={alternar} aria-expanded={aberto}>
            {aberto ? 'Fechar' : 'Ver jornada'}
          </button>
        </td>
      </tr>
      {aberto ? (
        <tr>
          <td colSpan={8}>
            <Jornada dispositivoId={d.dispositivo_id} />
          </td>
        </tr>
      ) : null}
    </>
  );
}

function Jornada({ dispositivoId }: { dispositivoId: string }) {
  const [eventos, setEventos] = useState<Evento[] | null>(null);
  const [erro, setErro] = useState<string | null>(null);

  useEffect(() => {
    eventosDoDispositivo(dispositivoId)
      .then(setEventos)
      .catch((e) => setErro(mensagemDeErro(e)));
  }, [dispositivoId]);

  return (
    <Estado carregando={!eventos && !erro} erro={erro}>
      <ol className="linha-tempo jornada">
        {eventos?.map((e) => (
          <li key={e.id} className={e.tipo === 'CONTATO_WHATSAPP' ? 'destaque' : ''}>
            <span className="texto-suave">{dataHora(e.criado_em)}</span> {ROTULO_EVENTO[e.tipo]}{' '}
            <strong>
              {e.tipo === 'BUSCA'
                ? `"${e.termo_busca ?? ''}"`
                : e.prestadores
                  ? e.prestadores.nome_comercial || e.prestadores.nome_completo
                  : e.categorias?.nome ?? ''}
            </strong>
            {e.tipo !== 'FILTRO_CATEGORIA' && e.prestadores && e.categorias ? <span className="texto-suave"> · {e.categorias.nome}</span> : null}
          </li>
        ))}
      </ol>
    </Estado>
  );
}
