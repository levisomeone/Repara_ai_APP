import { numero } from '../lib/formatos';

// Gráficos simples em HTML/SVG: barras horizontais (ranking) e colunas (tempo).

type Linha = { rotulo: string; valor: number; detalhe?: string };

export function BarrasHorizontais({ linhas, vazio = 'Sem dados no período.' }: { linhas: Linha[]; vazio?: string }) {
  const maximo = Math.max(...linhas.map((l) => l.valor), 0);
  if (!linhas.length || maximo === 0) return <p className="texto-suave grafico-vazio">{vazio}</p>;
  return (
    <ul className="barras">
      {linhas.map((l) => (
        <li key={l.rotulo}>
          <div className="barras-topo">
            <span>{l.rotulo}</span>
            <strong>{numero(l.valor)}</strong>
          </div>
          <div className="barras-trilho">
            <div className="barras-preenchido" style={{ width: `${(l.valor / maximo) * 100}%` }} />
          </div>
          {l.detalhe ? <small className="texto-suave">{l.detalhe}</small> : null}
        </li>
      ))}
    </ul>
  );
}

type Serie = { nome: string; classe: string };

export function Colunas({
  rotulos,
  series,
  valores,
  altura = 180,
  rotuloACada = 1,
}: {
  rotulos: string[];
  series: Serie[];
  valores: number[][]; // valores[serie][indice]
  altura?: number;
  rotuloACada?: number;
}) {
  const totais = rotulos.map((_, i) => series.reduce((soma, _s, k) => soma + (valores[k][i] ?? 0), 0));
  const maximo = Math.max(...totais, 0);
  if (maximo === 0) return <p className="texto-suave grafico-vazio">Sem dados no período.</p>;

  return (
    <div>
      <div className="colunas" style={{ height: altura }}>
        {rotulos.map((rotulo, i) => (
          <div
            key={rotulo + i}
            className="coluna"
            title={`${rotulo}\n${series.map((s, k) => `${s.nome}: ${numero(valores[k][i])}`).join('\n')}`}
          >
            <div className="coluna-pilha" style={{ height: `${(totais[i] / maximo) * 100}%` }}>
              {series.map((s, k) =>
                valores[k][i] ? (
                  <div key={s.nome} className={s.classe} style={{ flexGrow: valores[k][i] }} />
                ) : null,
              )}
            </div>
          </div>
        ))}
      </div>
      <div className="colunas-eixo">
        {rotulos.map((rotulo, i) => (
          <span key={rotulo + i}>{i % rotuloACada === 0 ? rotulo : ''}</span>
        ))}
      </div>
      {series.length > 1 ? (
        <div className="legenda">
          {series.map((s) => (
            <span key={s.nome}>
              <i className={s.classe} /> {s.nome}
            </span>
          ))}
        </div>
      ) : null}
    </div>
  );
}
