import { useCallback, useEffect, useState } from 'react';

export type Tema = 'light' | 'dark';
const CHAVE = 'repara-admin-tema';

function temaAtual(): Tema {
  return document.documentElement.getAttribute('data-tema') === 'dark' ? 'dark' : 'light';
}

/** Tema claro/escuro: o valor inicial vem do index.html (escolha salva ou preferência do sistema). */
export function useTema(): [Tema, () => void] {
  const [tema, setTema] = useState<Tema>(temaAtual);

  useEffect(() => {
    document.documentElement.setAttribute('data-tema', tema);
  }, [tema]);

  const alternar = useCallback(() => {
    setTema((t) => {
      const novo: Tema = t === 'dark' ? 'light' : 'dark';
      try {
        localStorage.setItem(CHAVE, novo);
      } catch {
        // sem armazenamento: o tema vale só nesta visita
      }
      return novo;
    });
  }, []);

  return [tema, alternar];
}
