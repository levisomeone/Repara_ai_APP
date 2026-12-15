import { useEffect, useState } from 'react';
import { NavLink, Outlet, useLocation } from 'react-router';
import { contarDocumentos } from '../api/admin';
import { useSessao } from '../lib/sessao';
import { MODO_DEMO, supabase } from '../lib/supabase';
import { BotaoTema } from './BotaoTema';
import { Icone, type NomeIcone } from './Icone';

const MENU: { para: string; rotulo: string; icone: NomeIcone }[] = [
  { para: '/', rotulo: 'Dashboard', icone: 'grafico' },
  { para: '/aprovacoes', rotulo: 'Aprovação de perfis', icone: 'check' },
  { para: '/documentos', rotulo: 'Documentos', icone: 'documento' },
  { para: '/suporte', rotulo: 'Suporte', icone: 'balao' },
  { para: '/servicos', rotulo: 'Serviços', icone: 'ferramenta' },
  { para: '/bairros', rotulo: 'Bairros', icone: 'mapa' },
  { para: '/clientes', rotulo: 'Clientes', icone: 'pessoas' },
];

export default function Layout() {
  const sessao = useSessao();
  const email = sessao.fase === 'admin' ? sessao.sessao.user.email : '';
  const { pathname } = useLocation();
  const [documentosPendentes, setDocumentosPendentes] = useState(0);

  // O número de documentos esperando análise aparece no menu e se atualiza a cada troca de tela.
  useEffect(() => {
    contarDocumentos()
      .then((c) => setDocumentosPendentes(c.PENDENTE))
      .catch(() => setDocumentosPendentes(0));
  }, [pathname]);

  return (
    <div className="estrutura">
      <aside className="lateral">
        <div className="marca">
          <img src="/logo.svg" alt="" width={32} height={32} />
          <div>
            <strong>Repara Aí</strong>
            <span>Painel</span>
          </div>
        </div>
        <nav>
          {MENU.map((item) => (
            <NavLink key={item.para} to={item.para} end={item.para === '/'} className="item-menu">
              <Icone nome={item.icone} />
              {item.rotulo}
              {item.para === '/documentos' && documentosPendentes > 0 ? <span className="contador contador-menu">{documentosPendentes}</span> : null}
            </NavLink>
          ))}
        </nav>
        <div className="lateral-rodape">
          <BotaoTema />
          <span className="texto-suave" title={email}>{email}</span>
          {MODO_DEMO ? null : (
            <button className="link" onClick={() => supabase.auth.signOut()}>
              Sair
            </button>
          )}
        </div>
      </aside>
      <main className="conteudo">
        {MODO_DEMO ? (
          <div className="aviso faixa-demo">
            <strong>Modo demonstração:</strong> dados fictícios, sem banco. As alterações somem ao recarregar a página.
          </div>
        ) : null}
        <Outlet />
      </main>
    </div>
  );
}
