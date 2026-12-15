import { useCallback, useEffect, useRef, useState } from 'react';
import { atualizarChamado, listarChamados, mensagensDoChamado, responder } from '../api/admin';
import {
  ROTULO_CATEGORIA_CHAMADO,
  ROTULO_CHAMADO,
  ROTULO_STATUS,
  type Chamado,
  type Mensagem,
  type StatusChamado,
} from '../api/tipos';
import { Cabecalho, Estado, Selo } from '../componentes/Comuns';
import { dataHora, relativo, whatsappFormatado } from '../lib/formatos';
import { mensagemDeErro } from '../lib/supabase';

const FILTROS: { rotulo: string; status: StatusChamado[] | null }[] = [
  { rotulo: 'Em aberto', status: ['ABERTO', 'EM_ATENDIMENTO'] },
  { rotulo: 'Resolvidos', status: ['RESOLVIDO', 'FECHADO'] },
  { rotulo: 'Todos', status: null },
];
const TOM_STATUS = { ABERTO: 'alerta', EM_ATENDIMENTO: 'info', RESOLVIDO: 'sucesso', FECHADO: 'neutro' } as const;
const TOM_PRIORIDADE = { ALTA: 'erro', NORMAL: 'neutro', BAIXA: 'neutro' } as const;

export default function Suporte() {
  const [filtro, setFiltro] = useState(0);
  const [lista, setLista] = useState<Chamado[] | null>(null);
  const [erro, setErro] = useState<string | null>(null);
  const [selecionadoId, setSelecionadoId] = useState<number | null>(null);

  const carregar = useCallback(async () => {
    setErro(null);
    try {
      const chamados = await listarChamados(FILTROS[filtro].status);
      setLista(chamados);
      setSelecionadoId((atual) => (chamados.some((c) => c.id === atual) ? atual : chamados[0]?.id ?? null));
    } catch (e) {
      setErro(mensagemDeErro(e, 'Não foi possível carregar os chamados.'));
    }
  }, [filtro]);

  useEffect(() => {
    setLista(null);
    carregar();
  }, [carregar]);

  const selecionado = lista?.find((c) => c.id === selecionadoId) ?? null;

  return (
    <>
      <Cabecalho titulo="Suporte" descricao="Dúvidas, problemas e denúncias enviados pelo app." />
      <div className="barra-filtros">
        <div className="abas" role="tablist">
          {FILTROS.map((f, i) => (
            <button key={f.rotulo} role="tab" aria-selected={filtro === i} className={filtro === i ? 'ativo' : ''} onClick={() => setFiltro(i)}>
              {f.rotulo}
            </button>
          ))}
        </div>
        <button className="botao" onClick={carregar}>
          Atualizar
        </button>
      </div>

      <Estado carregando={!lista && !erro} erro={erro} vazio={lista && !lista.length ? 'Nenhum chamado aqui.' : false}>
        <div className="mestre-detalhe">
          <ul className="lista">
            {lista?.map((c) => (
              <li key={c.id}>
                <button className={`lista-item lista-item-texto${c.id === selecionadoId ? ' ativo' : ''}`} onClick={() => setSelecionadoId(c.id)}>
                  <div>
                    <strong>
                      #{c.id} · {c.assunto}
                    </strong>
                    <span className="texto-suave">
                      {ROTULO_CATEGORIA_CHAMADO[c.categoria]} · {c.origem === 'PRESTADOR' ? 'Prestador' : 'Cliente'}
                    </span>
                    <div className="selos">
                      <Selo tom={TOM_STATUS[c.status]}>{ROTULO_CHAMADO[c.status]}</Selo>
                      {c.prioridade === 'ALTA' ? <Selo tom="erro">Prioridade alta</Selo> : null}
                    </div>
                  </div>
                  <small className="texto-suave">{relativo(c.atualizado_em)}</small>
                </button>
              </li>
            ))}
          </ul>
          {selecionado ? <Conversa key={selecionado.id} chamado={selecionado} aoMudar={carregar} /> : null}
        </div>
      </Estado>
    </>
  );
}

function Conversa({ chamado: c, aoMudar }: { chamado: Chamado; aoMudar: () => void }) {
  const [mensagens, setMensagens] = useState<Mensagem[] | null>(null);
  const [texto, setTexto] = useState('');
  const [ocupado, setOcupado] = useState(false);
  const [erro, setErro] = useState<string | null>(null);
  const fim = useRef<HTMLDivElement>(null);

  const carregar = useCallback(() => {
    mensagensDoChamado(c.id)
      .then(setMensagens)
      .catch((e) => setErro(mensagemDeErro(e)));
  }, [c.id]);

  useEffect(carregar, [carregar]);
  // Com chaves: o efeito não pode devolver o resultado do scrollIntoView, que em
  // navegadores atuais é uma Promise e derruba a tela.
  useEffect(() => {
    fim.current?.scrollIntoView({ block: 'end' });
  }, [mensagens]);

  async function agir(acao: () => Promise<void>) {
    setOcupado(true);
    setErro(null);
    try {
      await acao();
      carregar();
      aoMudar();
    } catch (e) {
      setErro(mensagemDeErro(e));
    } finally {
      setOcupado(false);
    }
  }

  const denunciado = c.categoria === 'DENUNCIA' && c.prestadores;
  const contatoPrestador = c.origem === 'PRESTADOR' && c.prestadores;

  return (
    <article className="cartao detalhe">
      <header>
        <h2>
          #{c.id} · {c.assunto}
        </h2>
        <p className="texto-suave">
          Aberto em {dataHora(c.criado_em)} · {ROTULO_CATEGORIA_CHAMADO[c.categoria]}
          {c.resolvido_em ? ` · resolvido em ${dataHora(c.resolvido_em)}` : ''}
        </p>
      </header>

      <div className="controles">
        <label>
          Situação
          <select value={c.status} disabled={ocupado} onChange={(e) => agir(() => atualizarChamado(c.id, { status: e.target.value as StatusChamado }))}>
            {Object.entries(ROTULO_CHAMADO).map(([valor, rotulo]) => (
              <option key={valor} value={valor}>
                {rotulo}
              </option>
            ))}
          </select>
        </label>
        <label>
          Prioridade
          <select value={c.prioridade} disabled={ocupado} onChange={(e) => agir(() => atualizarChamado(c.id, { prioridade: e.target.value as Chamado['prioridade'] }))}>
            <option value="BAIXA">Baixa</option>
            <option value="NORMAL">Normal</option>
            <option value="ALTA">Alta</option>
          </select>
        </label>
        <Selo tom={TOM_PRIORIDADE[c.prioridade]}>{c.origem === 'PRESTADOR' ? 'Aberto por prestador' : 'Aberto por cliente'}</Selo>
      </div>

      <dl className="dados">
        <dt>Contato</dt>
        <dd>
          {c.nome_contato || (contatoPrestador ? c.prestadores!.nome_comercial || c.prestadores!.nome_completo : 'Não informado')}
          {c.contato ? ` · ${c.contato}` : ''}
          {contatoPrestador ? (
            <>
              {' · '}
              <a href={`https://wa.me/${c.prestadores!.whatsapp}`} target="_blank" rel="noreferrer">
                {whatsappFormatado(c.prestadores!.whatsapp)}
              </a>
            </>
          ) : null}
        </dd>
        {denunciado ? (
          <>
            <dt>Perfil denunciado</dt>
            <dd>
              {c.prestadores!.nome_comercial || c.prestadores!.nome_completo} ({ROTULO_STATUS[c.prestadores!.status]}). Para desativar, use a tela de
              aprovação de perfis.
            </dd>
          </>
        ) : null}
        {!c.user_id ? (
          <>
            <dt>Resposta</dt>
            <dd className="texto-suave">
              Quem abriu não tem conta no app e não vê respostas por aqui. Responda pelo contato informado.
            </dd>
          </>
        ) : null}
      </dl>

      <div className="mensagens">
        {mensagens?.map((m) => (
          <div key={m.id} className={`mensagem ${m.autor === 'ADMIN' ? 'mensagem-equipe' : ''}`}>
            <p>{m.texto}</p>
            <small className="texto-suave">
              {m.autor === 'ADMIN' ? 'Equipe' : 'Usuário'} · {dataHora(m.criado_em)}
            </small>
          </div>
        ))}
        <div ref={fim} />
      </div>

      <form
        className="formulario"
        onSubmit={(e) => {
          e.preventDefault();
          if (texto.trim()) agir(async () => {
            await responder(c.id, texto);
            setTexto('');
          });
        }}
      >
        <label>
          Responder
          <textarea rows={3} value={texto} onChange={(e) => setTexto(e.target.value)} placeholder="Escreva a resposta para o usuário" maxLength={2000} />
        </label>
        <div className="acoes">
          <button className="botao botao-primario" disabled={ocupado || !texto.trim()}>
            Enviar resposta
          </button>
        </div>
      </form>
      {erro ? <div className="aviso aviso-erro">{erro}</div> : null}
    </article>
  );
}
