import { useCallback, useEffect, useMemo, useState, type ReactNode } from 'react';
import { contarPorStatus, historicoDoPrestador, listarPrestadores, marcarVerificado, moderar } from '../api/admin';
import { ROTULO_STATUS, type Moderacao, type Prestador, type StatusModeracao } from '../api/tipos';
import { Cabecalho, Estado, Selo } from '../componentes/Comuns';
import { dataHora, documentoFormatado, relativo, whatsappFormatado } from '../lib/formatos';
import { mensagemDeErro, urlDaFoto } from '../lib/supabase';

const ABAS: StatusModeracao[] = ['PENDENTE', 'APROVADO', 'REJEITADO', 'INATIVO'];
const TOM = { PENDENTE: 'alerta', APROVADO: 'sucesso', REJEITADO: 'erro', INATIVO: 'neutro' } as const;

export default function Aprovacoes() {
  const [aba, setAba] = useState<StatusModeracao>('PENDENTE');
  const [contagem, setContagem] = useState<Record<StatusModeracao, number> | null>(null);
  const [lista, setLista] = useState<Prestador[] | null>(null);
  const [erro, setErro] = useState<string | null>(null);
  const [selecionadoId, setSelecionadoId] = useState<string | null>(null);
  const [filtro, setFiltro] = useState('');

  const carregar = useCallback(async () => {
    setErro(null);
    try {
      const [prestadores, contagens] = await Promise.all([listarPrestadores(aba), contarPorStatus()]);
      setLista(prestadores);
      setContagem(contagens);
      setSelecionadoId((atual) => (prestadores.some((p) => p.id === atual) ? atual : prestadores[0]?.id ?? null));
    } catch (e) {
      setErro(mensagemDeErro(e, 'Não foi possível carregar os perfis.'));
    }
  }, [aba]);

  useEffect(() => {
    setLista(null);
    carregar();
  }, [carregar]);

  const visiveis = useMemo(() => {
    const termo = filtro.trim().toLowerCase();
    if (!lista || !termo) return lista ?? [];
    return lista.filter((p) =>
      [p.nome_completo, p.nome_comercial, p.profissao, p.whatsapp, p.cpf_cnpj].some((v) => v?.toLowerCase().includes(termo)),
    );
  }, [lista, filtro]);

  const selecionado = visiveis.find((p) => p.id === selecionadoId) ?? null;

  return (
    <>
      <Cabecalho titulo="Aprovação de perfis" descricao="Perfis só aparecem no app depois de aprovados aqui." />

      <div className="barra-filtros">
        <div className="abas" role="tablist">
          {ABAS.map((s) => (
            <button key={s} role="tab" aria-selected={aba === s} className={aba === s ? 'ativo' : ''} onClick={() => setAba(s)}>
              {ROTULO_STATUS[s]}
              {contagem ? <span className="contador">{contagem[s]}</span> : null}
            </button>
          ))}
        </div>
        <input type="search" placeholder="Buscar por nome, profissão, WhatsApp ou CPF" value={filtro} onChange={(e) => setFiltro(e.target.value)} />
      </div>

      <Estado carregando={!lista && !erro} erro={erro} vazio={lista && !visiveis.length ? 'Nenhum perfil aqui.' : false}>
        <div className="mestre-detalhe">
          <ul className="lista">
            {visiveis.map((p) => (
              <li key={p.id}>
                <button className={`lista-item${p.id === selecionadoId ? ' ativo' : ''}`} onClick={() => setSelecionadoId(p.id)}>
                  <Avatar prestador={p} />
                  <div>
                    <strong>{p.nome_comercial || p.nome_completo}</strong>
                    <span className="texto-suave">
                      {p.profissao} · {p.categorias?.nome}
                    </span>
                  </div>
                  <small className="texto-suave">{relativo(p.atualizado_em)}</small>
                </button>
              </li>
            ))}
          </ul>
          {selecionado ? <Detalhe key={selecionado.id} prestador={selecionado} aoMudar={carregar} /> : null}
        </div>
      </Estado>
    </>
  );
}

function Avatar({ prestador, grande }: { prestador: Prestador; grande?: boolean }) {
  const foto = urlDaFoto(prestador.avatar_path);
  const nome = prestador.nome_comercial || prestador.nome_completo;
  return foto ? (
    <img className={`avatar${grande ? ' avatar-grande' : ''}`} src={foto} alt="" />
  ) : (
    <span className={`avatar avatar-vazio${grande ? ' avatar-grande' : ''}`}>{nome.charAt(0).toUpperCase()}</span>
  );
}

function Detalhe({ prestador: p, aoMudar }: { prestador: Prestador; aoMudar: () => void }) {
  const [historico, setHistorico] = useState<Moderacao[]>([]);
  const [motivo, setMotivo] = useState('');
  const [rejeitando, setRejeitando] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  const [erro, setErro] = useState<string | null>(null);

  useEffect(() => {
    historicoDoPrestador(p.id).then(setHistorico).catch(() => setHistorico([]));
  }, [p.id, p.status]);

  async function agir(acao: () => Promise<void>) {
    setOcupado(true);
    setErro(null);
    try {
      await acao();
      setRejeitando(false);
      setMotivo('');
      aoMudar();
    } catch (e) {
      setErro(mensagemDeErro(e));
    } finally {
      setOcupado(false);
    }
  }

  return (
    <article className="cartao detalhe">
      <header className="detalhe-topo">
        <Avatar prestador={p} grande />
        <div>
          <h2>{p.nome_comercial || p.nome_completo}</h2>
          <p className="texto-suave">
            {p.profissao} · {p.categorias?.nome}
          </p>
          <div className="selos">
            <Selo tom={TOM[p.status]}>{ROTULO_STATUS[p.status]}</Selo>
            {p.verificado ? <Selo tom="info">Verificado</Selo> : null}
            {p.mei ? <Selo>MEI</Selo> : null}
            {p.cadastrado_por_admin ? <Selo>Cadastro assistido</Selo> : null}
          </div>
        </div>
      </header>

      {p.status === 'REJEITADO' && p.motivo_rejeicao ? <div className="aviso aviso-erro">Motivo da rejeição: {p.motivo_rejeicao}</div> : null}

      <div className="acoes">
        {p.status !== 'APROVADO' ? (
          <button className="botao botao-primario" disabled={ocupado} onClick={() => agir(() => moderar(p.id, 'APROVADO'))}>
            Aprovar
          </button>
        ) : null}
        {p.status !== 'REJEITADO' ? (
          <button className="botao botao-perigo" disabled={ocupado} onClick={() => setRejeitando((v) => !v)}>
            Rejeitar
          </button>
        ) : null}
        {p.status === 'APROVADO' ? (
          <button className="botao" disabled={ocupado} onClick={() => agir(() => moderar(p.id, 'INATIVO'))}>
            Desativar
          </button>
        ) : null}
        <button className="botao" disabled={ocupado} onClick={() => agir(() => marcarVerificado(p.id, !p.verificado))}>
          {p.verificado ? 'Remover selo de verificado' : 'Marcar como verificado'}
        </button>
      </div>

      {rejeitando ? (
        <div className="formulario caixa">
          <label>
            Motivo da rejeição (o prestador vai ler)
            <textarea rows={3} value={motivo} onChange={(e) => setMotivo(e.target.value)} placeholder="Ex.: a foto não mostra o rosto; o WhatsApp não é do titular." />
          </label>
          <button className="botao botao-perigo" disabled={ocupado || !motivo.trim()} onClick={() => agir(() => moderar(p.id, 'REJEITADO', motivo))}>
            Confirmar rejeição
          </button>
        </div>
      ) : null}
      {erro ? <div className="aviso aviso-erro">{erro}</div> : null}

      <dl className="dados">
        <Dado rotulo="Nome completo" valor={p.nome_completo} />
        <Dado rotulo="CPF/CNPJ" valor={documentoFormatado(p.cpf_cnpj)} />
        <Dado
          rotulo="WhatsApp"
          valor={
            <a href={`https://wa.me/${p.whatsapp}`} target="_blank" rel="noreferrer">
              {whatsappFormatado(p.whatsapp)}
            </a>
          }
        />
        <Dado rotulo="Bairro" valor={p.localidades?.nome ?? '—'} />
        <Dado rotulo="Endereço (não aparece no app)" valor={p.endereco || '—'} />
        <Dado rotulo="Atende em" valor={p.bairros_atendidos.join(', ') || '—'} />
        <Dado rotulo="Tipo de cliente" valor={p.atende.join(', ') || '—'} />
        <Dado rotulo="Destaque" valor={p.destaque || '—'} />
        <Dado rotulo="Sobre" valor={p.sobre || '—'} />
        <Dado rotulo="Serviços" valor={p.servicos.join(' · ') || '—'} />
        <Dado rotulo="Qualificações" valor={p.qualificacoes.join(' · ') || '—'} />
        <Dado
          rotulo="No mapa do app"
          valor={
            p.mostrar_no_mapa && p.latitude !== null
              ? 'Perto da posição que o prestador informou (nunca a exata)'
              : 'Perto do centro do bairro, se o bairro tiver coordenada'
          }
        />
        <Dado rotulo="Consentimento LGPD" valor={`Termo ${p.aceite_lgpd_versao}, aceito em ${dataHora(p.aceite_lgpd_em)}`} />
        <Dado rotulo="Cadastrado em" valor={dataHora(p.criado_em)} />
        <Dado rotulo="Última alteração" valor={dataHora(p.atualizado_em)} />
      </dl>

      <h3>Histórico</h3>
      <ol className="linha-tempo">
        {historico.map((h) => (
          <li key={h.id}>
            <strong>{h.status_anterior ? `${ROTULO_STATUS[h.status_anterior]} → ` : 'Cadastro: '}{ROTULO_STATUS[h.status_novo]}</strong>
            <span className="texto-suave"> · {dataHora(h.feito_em)}</span>
            {h.motivo ? <div className="texto-suave">Motivo: {h.motivo}</div> : null}
          </li>
        ))}
      </ol>
    </article>
  );
}

function Dado({ rotulo, valor }: { rotulo: string; valor: ReactNode }) {
  return (
    <>
      <dt>{rotulo}</dt>
      <dd>{valor}</dd>
    </>
  );
}
