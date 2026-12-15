import type { ReactNode } from 'react';

export function Cabecalho({ titulo, descricao, acoes }: { titulo: string; descricao?: string; acoes?: ReactNode }) {
  return (
    <header className="cabecalho">
      <div>
        <h1>{titulo}</h1>
        {descricao ? <p className="texto-suave">{descricao}</p> : null}
      </div>
      {acoes ? <div className="cabecalho-acoes">{acoes}</div> : null}
    </header>
  );
}

export function Estado({ carregando, erro, vazio, children }: { carregando?: boolean; erro?: string | null; vazio?: string | false; children?: ReactNode }) {
  if (carregando) return <div className="estado texto-suave">Carregando…</div>;
  if (erro) return <div className="estado aviso aviso-erro">{erro}</div>;
  if (vazio) return <div className="estado texto-suave">{vazio}</div>;
  return <>{children}</>;
}

type Tom = 'neutro' | 'sucesso' | 'alerta' | 'erro' | 'info';

export function Selo({ tom = 'neutro', children }: { tom?: Tom; children: ReactNode }) {
  return <span className={`selo selo-${tom}`}>{children}</span>;
}

export function Periodo({ valor, onChange }: { valor: number; onChange: (dias: number) => void }) {
  return (
    <div className="segmentado" role="group" aria-label="Período">
      {[7, 30, 90, 365].map((dias) => (
        <button key={dias} className={valor === dias ? 'ativo' : ''} onClick={() => onChange(dias)}>
          {dias === 365 ? '12 meses' : `${dias} dias`}
        </button>
      ))}
    </div>
  );
}
