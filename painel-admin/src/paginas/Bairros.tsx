import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { listarLocalidades, salvarLocalidade } from '../api/admin';
import { ROTULO_LOCALIDADE, type Localidade, type TipoLocalidade } from '../api/tipos';
import { Cabecalho, Estado, Selo } from '../componentes/Comuns';
import { Icone } from '../componentes/Icone';
import { mensagemDeErro } from '../lib/supabase';

const TIPOS = Object.keys(ROTULO_LOCALIDADE) as TipoLocalidade[];

// Lê o texto copiado do Google Maps: "-6.0917, -39.4500".
function lerCoordenadas(texto: string): { latitude: number | null; longitude: number | null } | string {
  if (!texto.trim()) return { latitude: null, longitude: null };
  const partes = texto.match(/^\s*(-?\d+(?:\.\d+)?)\s*[,;]\s*(-?\d+(?:\.\d+)?)\s*$/);
  if (!partes) return 'Cole no formato do Google Maps, por exemplo: -6.0917, -39.4500';
  const latitude = Number(partes[1]);
  const longitude = Number(partes[2]);
  // Retângulo do Ceará: pega número trocado ou sem o sinal de menos.
  if (latitude < -8 || latitude > -2.5 || longitude < -41.6 || longitude > -37) {
    return 'Esse ponto fica fora do Ceará. Confira os sinais e a ordem (latitude primeiro).';
  }
  return { latitude, longitude };
}

export default function Bairros() {
  const [lista, setLista] = useState<Localidade[] | null>(null);
  const [selecionadaId, setSelecionadaId] = useState<number | null>(null);
  const [erro, setErro] = useState<string | null>(null);
  const [novo, setNovo] = useState('');

  const carregar = useCallback(async () => {
    try {
      const localidades = await listarLocalidades();
      setLista(localidades);
      setSelecionadaId((atual) => atual ?? localidades[0]?.id ?? null);
    } catch (e) {
      setErro(mensagemDeErro(e, 'Não foi possível carregar os bairros.'));
    }
  }, []);

  useEffect(() => {
    carregar();
  }, [carregar]);

  async function criar(e: FormEvent) {
    e.preventDefault();
    if (!novo.trim()) return;
    setErro(null);
    try {
      await salvarLocalidade({ nome: novo.trim() });
      setNovo('');
      carregar();
    } catch (err) {
      setErro(mensagemDeErro(err));
    }
  }

  const selecionada = lista?.find((l) => l.id === selecionadaId) ?? null;
  const semPonto = lista?.filter((l) => l.ativo && l.latitude === null).length ?? 0;

  return (
    <>
      <Cabecalho titulo="Bairros" descricao="Bairros, distritos e sítios oferecidos pelo app, com o ponto usado no mapa e na distância." />
      {semPonto ? (
        <div className="aviso" style={{ marginBottom: 16 }}>
          {semPonto === 1 ? '1 local está sem coordenada' : `${semPonto} locais estão sem coordenada`}. Quem mora{' '}
          {semPonto === 1 ? 'nele' : 'neles'} só aparece no mapa e com distância se tiver informado a própria posição.
        </div>
      ) : null}
      <Estado carregando={!lista && !erro} erro={!lista ? erro : null}>
        <div className="mestre-detalhe">
          <div>
            <ul className="lista">
              {lista?.map((l) => (
                <li key={l.id}>
                  <button className={`lista-item lista-item-texto${l.id === selecionadaId ? ' ativo' : ''}`} onClick={() => setSelecionadaId(l.id)}>
                    <div>
                      <strong>{l.nome}</strong>
                      <span className="texto-suave">
                        {ROTULO_LOCALIDADE[l.tipo]} · {l.prestadores[0]?.count ?? 0} {l.prestadores[0]?.count === 1 ? 'prestador' : 'prestadores'}
                      </span>
                    </div>
                    {!l.ativo ? <Selo>Oculto</Selo> : l.latitude === null ? <Selo tom="alerta">Sem coordenada</Selo> : null}
                  </button>
                </li>
              ))}
            </ul>
            <form className="linha-form" onSubmit={criar}>
              <input placeholder="Novo bairro, distrito ou sítio" value={novo} onChange={(e) => setNovo(e.target.value)} maxLength={60} />
              <button className="botao" disabled={!novo.trim()}>
                <Icone nome="mais" tamanho={16} /> Criar
              </button>
            </form>
            {erro && lista ? <div className="aviso aviso-erro">{erro}</div> : null}
          </div>
          {selecionada ? <Editor key={selecionada.id} local={selecionada} aoMudar={carregar} /> : null}
        </div>
      </Estado>
    </>
  );
}

function Editor({ local, aoMudar }: { local: Localidade; aoMudar: () => void }) {
  const [nome, setNome] = useState(local.nome);
  const [tipo, setTipo] = useState(local.tipo);
  const [ponto, setPonto] = useState(local.latitude === null ? '' : `${local.latitude}, ${local.longitude}`);
  const [erro, setErro] = useState<string | null>(null);
  const [salvo, setSalvo] = useState(false);
  const coordenadas = lerCoordenadas(ponto);

  async function executar(acao: () => Promise<void>) {
    setErro(null);
    setSalvo(false);
    try {
      await acao();
      setSalvo(true);
      aoMudar();
    } catch (e) {
      setErro(mensagemDeErro(e));
    }
  }

  function salvar(e: FormEvent) {
    e.preventDefault();
    if (typeof coordenadas === 'string') return setErro(coordenadas);
    executar(() => salvarLocalidade({ id: local.id, nome: nome.trim(), tipo, ...coordenadas }));
  }

  return (
    <article className="cartao detalhe">
      <h2>{local.nome}</h2>
      <form className="formulario" onSubmit={salvar}>
        <label>
          Nome
          <input value={nome} onChange={(e) => setNome(e.target.value)} maxLength={60} required />
        </label>
        <label>
          Tipo
          <select value={tipo} onChange={(e) => setTipo(e.target.value as TipoLocalidade)}>
            {TIPOS.map((t) => (
              <option key={t} value={t}>
                {ROTULO_LOCALIDADE[t]}
              </option>
            ))}
          </select>
        </label>
        <label>
          Coordenadas (latitude, longitude)
          <input value={ponto} onChange={(e) => setPonto(e.target.value)} placeholder="-6.0917, -39.4500" inputMode="text" />
        </label>
        <p className="texto-suave">
          No Google Maps, clique com o botão direito no meio do bairro e clique nos números que aparecem para copiar. Depois cole aqui.
        </p>
        {typeof coordenadas !== 'string' && coordenadas.latitude !== null ? (
          <a
            className="link"
            href={`https://www.openstreetmap.org/?mlat=${coordenadas.latitude}&mlon=${coordenadas.longitude}#map=16/${coordenadas.latitude}/${coordenadas.longitude}`}
            target="_blank"
            rel="noreferrer"
          >
            Conferir este ponto no mapa
          </a>
        ) : null}
        <div className="acoes">
          <button className="botao botao-primario" disabled={!nome.trim()}>
            Salvar
          </button>
          <button type="button" className="botao" onClick={() => executar(() => salvarLocalidade({ id: local.id, nome: local.nome, ativo: !local.ativo }))}>
            {local.ativo ? 'Ocultar do app' : 'Mostrar no app'}
          </button>
          {salvo ? <span className="texto-sucesso">Salvo.</span> : null}
        </div>
      </form>
      {erro ? <div className="aviso aviso-erro">{erro}</div> : null}
    </article>
  );
}
