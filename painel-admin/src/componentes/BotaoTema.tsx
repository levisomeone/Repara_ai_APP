import { useTema } from '../lib/tema';
import { Icone } from './Icone';

export function BotaoTema({ flutuante = false }: { flutuante?: boolean }) {
  const [tema, alternar] = useTema();
  const escuro = tema === 'dark';
  return (
    <button
      type="button"
      className={flutuante ? 'botao-tema botao-tema-flutuante' : 'botao-tema'}
      onClick={alternar}
      aria-label={escuro ? 'Mudar para o modo claro' : 'Mudar para o modo escuro'}
      title={escuro ? 'Mudar para o modo claro' : 'Mudar para o modo escuro'}
    >
      <Icone nome={escuro ? 'sol' : 'lua'} />
      {flutuante ? null : escuro ? 'Modo claro' : 'Modo escuro'}
    </button>
  );
}
