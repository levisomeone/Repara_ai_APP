import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { excluirServico, listarCategorias, listarServicos, salvarCategoria, salvarServico } from '../api/admin';
import type { Categoria, Servico } from '../api/tipos';
import { Cabecalho, Estado, Selo } from '../componentes/Comuns';
import { Icone } from '../componentes/Icone';
import { mensagemDeErro } from '../lib/supabase';

type CategoriaComTotal = Categoria & { prestadores: { count: number }[] };

// Ícones de categoria que existem no design do Figma (componente Icon do protótipo).
const ICONES = ['zap', 'brick', 'wrench', 'brush', 'sparkles', 'cake', 'palette', 'heart', 'home', 'house', 'building', 'camera', 'shield', 'award', 'user', 'grid'];

export default function Servicos() {
  const [categorias, setCategorias] = useState<CategoriaComTotal[] | null>(null);
  const [selecionadaId, setSelecionadaId] = useState<number | null>(null);
  const [erro, setErro] = useState<string | null>(null);
  const [novaCategoria, setNovaCategoria] = useState('');

  const carregar = useCallback(async () => {
    try {
      const lista = await listarCategorias();
      setCategorias(lista);
      setSelecionadaId((atual) => atual ?? lista[0]?.id ?? null);
    } catch (e) {
      setErro(mensagemDeErro(e, 'Não foi possível carregar as categorias.'));
    }
  }, []);

  useEffect(() => {
    carregar();
  }, [carregar]);

  async function criarCategoria(e: FormEvent) {
    e.preventDefault();
    if (!novaCategoria.trim()) return;
    setErro(null);
    try {
      await salvarCategoria({ nome: novaCategoria.trim(), ordem: (categorias?.length ?? 0) + 1 });
      setNovaCategoria('');
      carregar();
    } catch (err) {
      setErro(mensagemDeErro(err));
    }
  }

  const selecionada = categorias?.find((c) => c.id === selecionadaId) ?? null;

  return (
    <>
      <Cabecalho
        titulo="Serviços"
        descricao="Áreas de atuação que aparecem como filtros no app e os serviços aceitos em cada uma."
      />
      <Estado carregando={!categorias && !erro} erro={!categorias ? erro : null}>
        <div className="mestre-detalhe">
          <div>
            <ul className="lista">
              {categorias?.map((c) => (
                <li key={c.id}>
                  <button className={`lista-item lista-item-texto${c.id === selecionadaId ? ' ativo' : ''}`} onClick={() => setSelecionadaId(c.id)}>
                    <div>
                      <strong>{c.nome}</strong>
                      <span className="texto-suave">{c.prestadores[0]?.count ?? 0} prestadores cadastrados</span>
                    </div>
                    {!c.ativo ? <Selo>Oculta</Selo> : null}
                  </button>
                </li>
              ))}
            </ul>
            <form className="linha-form" onSubmit={criarCategoria}>
              <input placeholder="Nova área de atuação" value={novaCategoria} onChange={(e) => setNovaCategoria(e.target.value)} maxLength={40} />
              <button className="botao" disabled={!novaCategoria.trim()}>
                <Icone nome="mais" tamanho={16} /> Criar
              </button>
            </form>
            {erro && categorias ? <div className="aviso aviso-erro">{erro}</div> : null}
          </div>
          {selecionada ? <EditorCategoria key={selecionada.id} categoria={selecionada} aoMudar={carregar} /> : null}
        </div>
      </Estado>
    </>
  );
}

function EditorCategoria({ categoria, aoMudar }: { categoria: CategoriaComTotal; aoMudar: () => void }) {
  const [nome, setNome] = useState(categoria.nome);
  const [icone, setIcone] = useState(categoria.icone);
  const [ordem, setOrdem] = useState(categoria.ordem);
  const [servicos, setServicos] = useState<Servico[] | null>(null);
  const [novoServico, setNovoServico] = useState('');
  const [erro, setErro] = useState<string | null>(null);
  const [salvo, setSalvo] = useState(false);

  const carregarServicos = useCallback(() => {
    listarServicos(categoria.id)
      .then(setServicos)
      .catch((e) => setErro(mensagemDeErro(e)));
  }, [categoria.id]);

  useEffect(carregarServicos, [carregarServicos]);

  async function executar(acao: () => Promise<void>, depois: () => void) {
    setErro(null);
    setSalvo(false);
    try {
      await acao();
      depois();
    } catch (e) {
      setErro(mensagemDeErro(e));
    }
  }

  return (
    <article className="cartao detalhe">
      <h2>{categoria.nome}</h2>
      <div className="formulario grade-campos">
        <label>
          Nome
          <input value={nome} onChange={(e) => setNome(e.target.value)} maxLength={40} />
        </label>
        <label>
          Ícone no app
          <select value={icone} onChange={(e) => setIcone(e.target.value)}>
            {[...new Set([icone, ...ICONES])].map((i) => (
              <option key={i} value={i}>
                {i}
              </option>
            ))}
          </select>
        </label>
        <label>
          Ordem
          <input type="number" min={1} value={ordem} onChange={(e) => setOrdem(Number(e.target.value))} />
        </label>
      </div>
      <div className="acoes">
        <button
          className="botao botao-primario"
          onClick={() => executar(() => salvarCategoria({ id: categoria.id, nome: nome.trim(), icone, ordem }), () => {
            setSalvo(true);
            aoMudar();
          })}
        >
          Salvar
        </button>
        <button className="botao" onClick={() => executar(() => salvarCategoria({ id: categoria.id, nome: categoria.nome, ativo: !categoria.ativo }), aoMudar)}>
          {categoria.ativo ? 'Ocultar do app' : 'Mostrar no app'}
        </button>
        {salvo ? <span className="texto-sucesso">Salvo.</span> : null}
      </div>
      {!categoria.ativo ? (
        <div className="aviso">Esta área está oculta: os prestadores dela não aparecem no catálogo do app.</div>
      ) : null}

      <h3>Serviços aceitos</h3>
      <p className="texto-suave">Sugestões mostradas ao prestador no cadastro. Desative em vez de excluir quando já houver prestadores usando.</p>
      <Estado carregando={!servicos} vazio={servicos && !servicos.length ? 'Nenhum serviço cadastrado nesta área.' : false}>
        <ul className="tabela-simples">
          {servicos?.map((s) => (
            <li key={s.id} className={s.ativo ? '' : 'desativado'}>
              <span>{s.nome}</span>
              <div className="acoes">
                <button className="link" onClick={() => executar(() => salvarServico({ ...s, ativo: !s.ativo }), carregarServicos)}>
                  {s.ativo ? 'Desativar' : 'Ativar'}
                </button>
                <button
                  className="link link-perigo"
                  aria-label={`Excluir ${s.nome}`}
                  onClick={() => {
                    if (confirm(`Excluir o serviço "${s.nome}"?`)) executar(() => excluirServico(s.id), carregarServicos);
                  }}
                >
                  <Icone nome="lixo" tamanho={16} />
                </button>
              </div>
            </li>
          ))}
        </ul>
      </Estado>
      <form
        className="linha-form"
        onSubmit={(e) => {
          e.preventDefault();
          if (novoServico.trim())
            executar(() => salvarServico({ categoria_id: categoria.id, nome: novoServico.trim(), ordem: (servicos?.length ?? 0) + 1 }), () => {
              setNovoServico('');
              carregarServicos();
            });
        }}
      >
        <input placeholder="Novo serviço (ex.: Instalação de ar-condicionado)" value={novoServico} onChange={(e) => setNovoServico(e.target.value)} maxLength={60} />
        <button className="botao" disabled={!novoServico.trim()}>
          <Icone nome="mais" tamanho={16} /> Adicionar
        </button>
      </form>
      {erro ? <div className="aviso aviso-erro">{erro}</div> : null}
    </article>
  );
}
