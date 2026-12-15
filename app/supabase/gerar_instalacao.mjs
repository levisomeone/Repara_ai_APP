// Junta todas as migrações num único arquivo para colar no SQL Editor do Supabase.
// Uso: npm run db:instalacao, dentro da pasta supabase  (rode de novo sempre que criar ou mudar uma migração)
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const pasta = fileURLToPath(new URL('./migrations', import.meta.url));
const arquivos = readdirSync(pasta).filter((n) => n.endsWith('.sql')).sort();

const partes = arquivos.map((n) => `-- >>>>>>>>>> ${n}\n\n${readFileSync(`${pasta}/${n}`, 'utf8').trim()}\n`);
const sql = `-- =============================================================================
-- Repara Aí — INSTALAÇÃO COMPLETA DO BANCO (gerado por gerar_instalacao.mjs)
--
-- Cole tudo no SQL Editor de um projeto Supabase NOVO e clique em Run.
-- Roda uma vez só. Está entre BEGIN e COMMIT: se der qualquer erro, nada é
-- criado e você pode rodar de novo depois de corrigir.
--
-- Inclui: ${arquivos.join(', ')}
-- =============================================================================

begin;

${partes.join('\n')}
commit;
`;
writeFileSync(fileURLToPath(new URL('./instalar_tudo.sql', import.meta.url)), sql);
console.log(`instalar_tudo.sql gerado com ${arquivos.length} migrações.`);
