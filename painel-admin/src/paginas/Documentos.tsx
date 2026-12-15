import { useCallback, useEffect, useState } from 'react';
import { contarDocumentos, listarDocumentos, moderarDocumento, urlsDosDocumentos } from '../api/admin';
import { ROTULO_STATUS_DOCUMENTO, ROTULO_TIPO_DOCUMENTO, type Documento, type StatusDocumento } from '../api/tipos';
import { Cabecalho, Estado, Selo } from '../componentes/Comuns';
import { dataHora, relativo } from '../lib/formatos';
import { mensagemDeErro } from '../lib/supabase';

const ABAS: StatusDocumento[] = ['PENDENTE', 'APROVADO', 'REJEITADO'];

export default function Documentos() {
  const [aba, setAba] = useState<StatusDocumento>('PENDENTE');
  const [contagem, setContagem] = useState<Record<StatusDocumento, number> | null>(null);
  const [lista, setLista] = useState<Documento[] | null>(null);
  const [urls, setUrls] = useState<Record<string, string>>({});
  const [erro, setErro] = useState<string | null>(null);
  const [ampliado, setAmpliado] = useState<Documento | null>(null);

  const carregar = useCallback(async () => {
    setErro(null);
    try {
      const [documentos, contagens] = await Promise.all([listarDocumentos(aba), contarDocumentos()]);
      setLista(documentos);
      setContagem(contagens);
      // As imagens estão num bucket privado: cada uma abre por um endereço assinado, de curta duração.
      setUrls(await urlsDosDocumentos(documentos.map((d) => d.arquivo_path)));
    } catch (e) {
      setErro(mensagemDeErro(e, 'Não foi possível carregar os documentos.'));
    }
  }, [aba]);

  useEffect(() => {
    setLista(null);
    carregar();
  }, [carregar]);

  return (
    <>
      <Cabecalho
        titulo="Documentos e portfólio"
        descricao="Certificados, graduações e fotos de trabalhos só aparecem para os clientes depois de aprovados aqui."
      />

      <div className="barra-filtros">
        <div className="abas" role="tablist">
          {ABAS.map((s) => (
            <button key={s} role="tab" aria-selected={aba === s} className={aba === s ? 'ativo' : ''} onClick={() => setAba(s)}>
              {ROTULO_STATUS_DOCUMENTO[s]}
              {contagem ? <span className="contador">{contagem[s]}</span> : null}
            </button>
          ))}
        </div>
      </div>

      <div className="aviso">
        Confira se a imagem é mesmo do prestador e se combina com o que ele diz (nome no certificado, curso, instituição).
        Recuse imagens com CPF, endereço completo ou dados de terceiros visíveis, e peça que ele envie de novo coberto.
      </div>

      <Estado carregando={!lista && !erro} erro={erro} vazio={lista && !lista.length ? 'Nenhum documento aqui.' : false}>
        <div className="grade-documentos">
          {lista?.map((d) => (
            <CartaoDocumento key={d.id} documento={d} url={urls[d.arquivo_path]} aoAmpliar={() => setAmpliado(d)} aoMudar={carregar} />
          ))}
        </div>
      </Estado>

      {ampliado ? <Ampliado documento={ampliado} url={urls[ampliado.arquivo_path]} aoFechar={() => setAmpliado(null)} /> : null}
    </>
  );
}

function CartaoDocumento({
  documento: d,
  url,
  aoAmpliar,
  aoMudar,
}: {
  documento: Documento;
  url: string | undefined;
  aoAmpliar: () => void;
  aoMudar: () => void;
}) {
  const [recusando, setRecusando] = useState(false);
  const [motivo, setMotivo] = useState('');
  const [ocupado, setOcupado] = useState(false);
  const [erro, setErro] = useState<string | null>(null);
  const dono = d.prestadores;
  const nome = dono?.nome_comercial || dono?.nome_completo || 'Prestador';

  async function agir(status: StatusDocumento, texto?: string) {
    setOcupado(true);
    setErro(null);
    try {
      await moderarDocumento(d.id, status, texto);
      aoMudar();
    } catch (e) {
      setErro(mensagemDeErro(e));
      setOcupado(false);
    }
  }

  return (
    <article className="cartao cartao-documento">
      <button className="miniatura" onClick={aoAmpliar} aria-label={`Ampliar: ${d.titulo}`} disabled={!url}>
        {url ? <img src={url} alt="" loading="lazy" /> : <span className="texto-suave">Imagem indisponível</span>}
      </button>

      <div className="documento-corpo">
        <div className="selos">
          <Selo tom="info">{ROTULO_TIPO_DOCUMENTO[d.tipo]}</Selo>
          {dono && dono.status !== 'APROVADO' ? <Selo tom="alerta">Perfil ainda não aprovado</Selo> : null}
        </div>
        <h2>{d.titulo}</h2>
        {d.descricao ? <p className="texto-suave">{d.descricao}</p> : null}
        <p className="texto-suave documento-dono">
          <strong>{nome}</strong>
          {dono?.profissao ? ` · ${dono.profissao}` : ''} · enviado {relativo(d.criado_em)}
        </p>
        {d.status === 'REJEITADO' && d.motivo_rejeicao ? (
          <div className="aviso aviso-erro">
            Motivo da recusa: {d.motivo_rejeicao}
            <div className="texto-suave">{dataHora(d.moderado_em)}</div>
          </div>
        ) : null}
        {d.status === 'APROVADO' ? <p className="texto-sucesso">Aprovado em {dataHora(d.moderado_em)}</p> : null}
      </div>

      <div className="acoes">
        {d.status !== 'APROVADO' ? (
          <button className="botao botao-primario" disabled={ocupado} onClick={() => agir('APROVADO')}>
            Aprovar
          </button>
        ) : null}
        {d.status !== 'REJEITADO' ? (
          <button className="botao botao-perigo" disabled={ocupado} onClick={() => setRecusando((v) => !v)}>
            {d.status === 'APROVADO' ? 'Retirar do perfil' : 'Recusar'}
          </button>
        ) : null}
      </div>

      {recusando ? (
        <div className="formulario caixa">
          <label>
            Motivo (o prestador vai ler)
            <textarea
              rows={3}
              value={motivo}
              onChange={(e) => setMotivo(e.target.value)}
              placeholder="Ex.: imagem desfocada; o nome no certificado não confere; apareceu o CPF, cubra e envie de novo."
            />
          </label>
          <button className="botao botao-perigo" disabled={ocupado || !motivo.trim()} onClick={() => agir('REJEITADO', motivo)}>
            Confirmar recusa
          </button>
        </div>
      ) : null}
      {erro ? <div className="aviso aviso-erro">{erro}</div> : null}
    </article>
  );
}

function Ampliado({ documento: d, url, aoFechar }: { documento: Documento; url: string | undefined; aoFechar: () => void }) {
  useEffect(() => {
    const aoTeclar = (e: KeyboardEvent) => e.key === 'Escape' && aoFechar();
    window.addEventListener('keydown', aoTeclar);
    return () => window.removeEventListener('keydown', aoTeclar);
  }, [aoFechar]);

  return (
    <div className="ampliado" role="dialog" aria-modal="true" aria-label={d.titulo} onClick={aoFechar}>
      <button className="ampliado-fechar" onClick={aoFechar} aria-label="Fechar">
        ×
      </button>
      {url ? <img src={url} alt={d.titulo} onClick={(e) => e.stopPropagation()} /> : null}
      <p onClick={(e) => e.stopPropagation()}>
        <strong>{d.titulo}</strong>
        {d.descricao ? ` — ${d.descricao}` : ''}
      </p>
    </div>
  );
}
