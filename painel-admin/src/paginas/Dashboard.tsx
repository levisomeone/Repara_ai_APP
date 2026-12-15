import { useEffect, useState } from 'react';
import { Link } from 'react-router';
import { resumoDoPainel } from '../api/admin';
import { ROTULO_CATEGORIA_CHAMADO, type ResumoPainel } from '../api/tipos';
import { Cabecalho, Estado, Periodo } from '../componentes/Comuns';
import { BarrasHorizontais, Colunas } from '../componentes/Graficos';
import { DIAS_SEMANA, data, diasAtrasISO, hojeISO, numero } from '../lib/formatos';
import { mensagemDeErro } from '../lib/supabase';

export default function Dashboard() {
  const [dias, setDias] = useState(30);
  const [resumo, setResumo] = useState<ResumoPainel | null>(null);
  const [erro, setErro] = useState<string | null>(null);

  useEffect(() => {
    let ativo = true;
    setErro(null);
    resumoDoPainel(diasAtrasISO(dias - 1), hojeISO())
      .then((r) => ativo && setResumo(r))
      .catch((e) => ativo && setErro(mensagemDeErro(e, 'Não foi possível carregar o painel.')));
    return () => {
      ativo = false;
    };
  }, [dias]);

  const t = resumo?.totais;
  const conversao = t && t.visualizacoes ? Math.round((t.contatos / t.visualizacoes) * 100) : 0;
  // Em períodos longos, agrupa os dias em semanas para o gráfico continuar legível.
  const porDia = resumo?.por_dia ?? [];
  const agrupar = porDia.length > 90 ? 7 : 1;
  const blocos = Array.from({ length: Math.ceil(porDia.length / agrupar) }, (_, i) => porDia.slice(i * agrupar, (i + 1) * agrupar));

  return (
    <>
      <Cabecalho
        titulo="Dashboard"
        descricao="Visão geral do uso do app e da plataforma."
        acoes={<Periodo valor={dias} onChange={setDias} />}
      />
      <Estado carregando={!resumo && !erro} erro={erro}>
        {resumo && t ? (
          <>
            <section className="indicadores">
              <Indicador rotulo="Aparelhos que usaram o app" valor={t.dispositivos} />
              <Indicador rotulo="Buscas" valor={t.buscas} />
              <Indicador rotulo="Perfis visualizados" valor={t.visualizacoes} />
              <Indicador rotulo="Contatos pelo WhatsApp" valor={t.contatos} destaque={`${conversao}% das visualizações`} />
              <Indicador rotulo="Prestadores no ar" valor={t.prestadores_aprovados} destaque={`${numero(t.novos_prestadores)} novos no período`} />
              <Indicador rotulo="Aguardando aprovação" valor={t.prestadores_pendentes} link="/aprovacoes" alerta={t.prestadores_pendentes > 0} />
              <Indicador rotulo="Chamados em aberto" valor={t.chamados_abertos} link="/suporte" alerta={t.chamados_abertos > 0} />
            </section>

            <section className="grade-2">
              <div className="cartao">
                <h2>Profissionais mais procurados</h2>
                <p className="texto-suave">Contatos pelo WhatsApp por área de serviço.</p>
                <BarrasHorizontais
                  linhas={resumo.por_categoria.map((c) => ({
                    rotulo: c.nome,
                    valor: c.contatos,
                    detalhe: `${numero(c.visualizacoes)} visualizações · ${numero(c.buscas)} buscas · ${numero(c.prestadores)} prestadores no ar`,
                  }))}
                />
              </div>
              <div className="cartao">
                <h2>O que as pessoas procuram</h2>
                <p className="texto-suave">Termos mais buscados: mostram os tipos de problema mais comuns.</p>
                <BarrasHorizontais
                  linhas={resumo.termos.map((x) => ({ rotulo: x.termo, valor: x.total }))}
                  vazio="Nenhuma busca no período."
                />
              </div>
            </section>

            <section className="cartao">
              <h2>Uso por {agrupar === 7 ? 'semana' : 'dia'}</h2>
              <Colunas
                rotulos={blocos.map((b) => data(b[0].dia))}
                series={[
                  { nome: 'Contatos', classe: 'serie-1' },
                  { nome: 'Visualizações', classe: 'serie-2' },
                  { nome: 'Buscas', classe: 'serie-3' },
                ]}
                valores={[
                  blocos.map((b) => b.reduce((s, d) => s + d.contatos, 0)),
                  blocos.map((b) => b.reduce((s, d) => s + d.visualizacoes, 0)),
                  blocos.map((b) => b.reduce((s, d) => s + d.buscas, 0)),
                ]}
                rotuloACada={Math.max(1, Math.ceil(blocos.length / 15))}
              />
            </section>

            <section className="grade-3">
              <div className="cartao">
                <h2>Dias da semana</h2>
                <p className="texto-suave">Acessos e contatos somados no período.</p>
                <Colunas
                  rotulos={resumo.por_dia_semana.map((d) => DIAS_SEMANA[d.dia_semana])}
                  series={[
                    { nome: 'Contatos', classe: 'serie-1' },
                    { nome: 'Outros acessos', classe: 'serie-2' },
                  ]}
                  valores={[
                    resumo.por_dia_semana.map((d) => d.contatos),
                    resumo.por_dia_semana.map((d) => d.acessos - d.contatos),
                  ]}
                  altura={140}
                />
              </div>
              <div className="cartao">
                <h2>Horários</h2>
                <p className="texto-suave">Acessos por hora do dia.</p>
                <Colunas
                  rotulos={resumo.por_hora.map((h) => `${h.hora}h`)}
                  series={[{ nome: 'Acessos', classe: 'serie-2' }]}
                  valores={[resumo.por_hora.map((h) => h.acessos)]}
                  altura={140}
                  rotuloACada={3}
                />
              </div>
              <div className="cartao">
                <h2>Chamados por tipo</h2>
                <p className="texto-suave">Abertos no período.</p>
                <BarrasHorizontais
                  linhas={resumo.chamados_por_categoria.map((c) => ({ rotulo: ROTULO_CATEGORIA_CHAMADO[c.categoria], valor: c.total }))}
                  vazio="Nenhum chamado no período."
                />
              </div>
            </section>
          </>
        ) : null}
      </Estado>
    </>
  );
}

function Indicador({ rotulo, valor, destaque, link, alerta }: { rotulo: string; valor: number; destaque?: string; link?: string; alerta?: boolean }) {
  const corpo = (
    <>
      <span className="indicador-rotulo">{rotulo}</span>
      <strong className="indicador-valor">{numero(valor)}</strong>
      {destaque ? <span className="texto-suave indicador-extra">{destaque}</span> : null}
    </>
  );
  const classe = `cartao indicador${alerta ? ' indicador-alerta' : ''}`;
  return link ? <Link to={link} className={classe}>{corpo}</Link> : <div className={classe}>{corpo}</div>;
}
