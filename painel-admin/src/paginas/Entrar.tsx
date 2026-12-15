import { useState, type FormEvent } from 'react';
import { BotaoTema } from '../componentes/BotaoTema';
import { mensagemDeErro, supabase } from '../lib/supabase';

export default function Entrar({ semAcesso }: { semAcesso: string | null }) {
  const [email, setEmail] = useState('');
  const [senha, setSenha] = useState('');
  const [ocupado, setOcupado] = useState(false);
  const [erro, setErro] = useState<string | null>(null);

  async function enviar(e: FormEvent) {
    e.preventDefault();
    setErro(null);
    setOcupado(true);
    const { error } = await supabase.auth.signInWithPassword({ email: email.trim(), password: senha });
    setOcupado(false);
    if (error) setErro(mensagemDeErro(error, 'Não foi possível entrar.'));
  }

  return (
    <div className="tela-central">
      <BotaoTema flutuante />
      <form className="cartao cartao-estreito formulario" onSubmit={enviar}>
        <div className="marca marca-grande">
          <img src="/logo.svg" alt="" width={40} height={40} />
          <div>
            <strong>Repara Aí</strong>
            <span>Painel administrativo</span>
          </div>
        </div>

        {semAcesso ? (
          <div className="aviso aviso-erro">
            A conta <strong>{semAcesso}</strong> não é de administrador.{' '}
            <button type="button" className="link" onClick={() => supabase.auth.signOut()}>
              Entrar com outra conta
            </button>
          </div>
        ) : (
          <>
            <label>
              E-mail
              <input type="email" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} required />
            </label>
            <label>
              Senha
              <input type="password" autoComplete="current-password" value={senha} onChange={(e) => setSenha(e.target.value)} required />
            </label>
            {erro ? <div className="aviso aviso-erro">{erro}</div> : null}
            <button className="botao botao-primario" disabled={ocupado}>
              {ocupado ? 'Entrando…' : 'Entrar'}
            </button>
          </>
        )}
      </form>
    </div>
  );
}
