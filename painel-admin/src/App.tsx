import { Navigate, Route, Routes } from 'react-router';
import Layout from './componentes/Layout';
import { useSessao } from './lib/sessao';
import { MODO_DEMO, supabaseConfigurado } from './lib/supabase';
import Aprovacoes from './paginas/Aprovacoes';
import Bairros from './paginas/Bairros';
import Clientes from './paginas/Clientes';
import Dashboard from './paginas/Dashboard';
import Documentos from './paginas/Documentos';
import Entrar from './paginas/Entrar';
import Servicos from './paginas/Servicos';
import Suporte from './paginas/Suporte';

export default function App() {
  const sessao = useSessao();

  if (!supabaseConfigurado && !MODO_DEMO) {
    return (
      <div className="tela-central">
        <div className="cartao cartao-estreito">
          <h1>Configuração pendente</h1>
          <p className="texto-suave">
            Defina <code>VITE_SUPABASE_URL</code> e <code>VITE_SUPABASE_PUBLISHABLE_KEY</code> no arquivo <code>.env</code>{' '}
            (local) ou nas variáveis de ambiente da Vercel/Netlify e gere o site de novo.
          </p>
        </div>
      </div>
    );
  }

  if (sessao.fase === 'carregando') return <div className="tela-central texto-suave">Carregando…</div>;
  if (sessao.fase !== 'admin') return <Entrar semAcesso={sessao.fase === 'sem_acesso' ? sessao.email : null} />;

  return (
    <Routes>
      <Route element={<Layout />}>
        <Route index element={<Dashboard />} />
        <Route path="aprovacoes" element={<Aprovacoes />} />
        <Route path="documentos" element={<Documentos />} />
        <Route path="suporte" element={<Suporte />} />
        <Route path="servicos" element={<Servicos />} />
        <Route path="bairros" element={<Bairros />} />
        <Route path="clientes" element={<Clientes />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
