import { createClient } from '@supabase/supabase-js';

const url = import.meta.env.VITE_SUPABASE_URL;
const chave = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;

// `npm run demo`: painel com dados fictícios, sem Supabase. Nunca ligado no site publicado.
export const MODO_DEMO = import.meta.env.VITE_MODO_DEMO === 'true';

export const supabaseConfigurado = Boolean(url && chave && !chave.includes('COLE_AQUI'));

// O painel usa a mesma chave publicável do app. Quem garante que só
// administradores leem e alteram os dados são as regras do banco (RLS).
export const supabase = createClient(url || 'http://localhost', chave || 'nao-configurado', {
  auth: { persistSession: true, autoRefreshToken: true },
});

export function urlDaFoto(caminho: string | null | undefined): string | null {
  if (!caminho || MODO_DEMO) return null;
  return supabase.storage.from('avatares').getPublicUrl(caminho).data.publicUrl;
}

// Mensagem legível para erros do Supabase.
export function mensagemDeErro(erro: unknown, padrao = 'Não foi possível concluir a ação.'): string {
  if (erro && typeof erro === 'object' && 'message' in erro) {
    const { message, code } = erro as { message: string; code?: string };
    if (code === 'P0001' || code === '42501' || code === 'P0002') return message;
    if (message.includes('prestadores_rejeicao_chk')) return 'Informe o motivo da rejeição.';
    if (message.includes('documentos_rejeicao_chk')) return 'Informe o motivo da recusa.';
    if (message.includes('duplicate key')) return 'Já existe um registro com esse nome.';
    if (/fetch/i.test(message)) return 'Sem conexão com o servidor. Verifique a internet.';
    if (code === 'invalid_credentials') return 'E-mail ou senha incorretos.';
  }
  return padrao;
}
