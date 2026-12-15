import type { Session } from '@supabase/supabase-js';
import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { MODO_DEMO, supabase } from './supabase';

type Estado =
  | { fase: 'carregando' }
  | { fase: 'deslogado' }
  | { fase: 'sem_acesso'; email: string }
  | { fase: 'admin'; sessao: Session };

const Contexto = createContext<Estado>({ fase: 'carregando' });

// Só considera "logado" quem o banco confirma como administrador (função is_admin).
async function avaliar(sessao: Session | null): Promise<Estado> {
  if (!sessao) return { fase: 'deslogado' };
  const { data, error } = await supabase.rpc('is_admin');
  if (error || data !== true) return { fase: 'sem_acesso', email: sessao.user.email ?? '' };
  return { fase: 'admin', sessao };
}

export function SessaoProvider({ children }: { children: ReactNode }) {
  const [estado, setEstado] = useState<Estado>(
    MODO_DEMO ? { fase: 'admin', sessao: { user: { email: 'demonstracao@repara.ai' } } as Session } : { fase: 'carregando' },
  );

  useEffect(() => {
    if (MODO_DEMO) return;
    let ativo = true;
    supabase.auth.getSession().then(({ data }) => avaliar(data.session).then((e) => ativo && setEstado(e)));
    const { data } = supabase.auth.onAuthStateChange((evento, sessao) => {
      if (evento === 'INITIAL_SESSION' || evento === 'TOKEN_REFRESHED') return;
      // Fora do callback, para não travar o cliente do Supabase.
      setTimeout(() => avaliar(sessao).then((e) => ativo && setEstado(e)), 0);
    });
    return () => {
      ativo = false;
      data.subscription.unsubscribe();
    };
  }, []);

  return <Contexto.Provider value={estado}>{children}</Contexto.Provider>;
}

export function useSessao() {
  return useContext(Contexto);
}
