-- =============================================================================
-- Repara Aí — 24 PROFISSIONAIS FICTÍCIOS PARA A APRESENTAÇÃO
--
-- Todos entram APROVADOS, com perfil completo (nome comercial, profissão,
-- destaque, sobre, serviços, qualificações, onde atende, WhatsApp, endereço,
-- bairro, bairros atendidos e posição no mapa). Nomes, telefones e endereços
-- são inventados. O nome completo começa com "[DEMO]", que não aparece no app
-- porque todos têm nome comercial; é por ele que a limpeza acha os registros.
--
-- Como usar: Supabase > SQL Editor > New query > cole este arquivo > Run.
-- Pode rodar de novo: perfis [DEMO] antigos são apagados antes de recriar.
-- Para tirar tudo, rode só o bloco "LIMPEZA" no fim do arquivo.
-- NÃO rode num banco com usuários reais.
-- =============================================================================

begin;

-- 1. Posição aproximada dos 8 bairros (pontos de demonstração). Sem isso a
--    distância e o mapa não funcionam. Os bairros ficam espalhados em volta do
--    Centro, e cada profissional tem o seu próprio ponto: quanto mais longe da
--    rua escolhida, mais difícil de ele aparecer no raio de 300 m. Ajuste os
--    bairros depois na tela "Bairros" do painel, se quiser (rodar este arquivo
--    de novo volta os 8 para estes valores).
update public.localidades l
   set latitude = v.lat, longitude = v.lng
  from (values
    ('Centro',            -6.0917, -39.4500),
    ('Moreira',           -6.0807, -39.4610),
    ('Paraíso',           -6.0807, -39.4500),
    ('São Sebastião',     -6.0807, -39.4390),
    ('Vila Aroeira',      -6.0917, -39.4610),
    ('Cohab',             -6.0917, -39.4390),
    ('Vila Nova',         -6.1027, -39.4610),
    ('Alto da Esperança', -6.1027, -39.4500)
  ) as v (nome, lat, lng)
 where l.nome = v.nome;

-- 2. Recomeça limpo se já tinha rodado antes.
delete from public.prestadores where nome_completo like '[DEMO]%';

-- 3. Os 24 profissionais.
insert into public.prestadores
  (nome_completo, nome_comercial, mei, profissao, destaque, sobre, categoria_id,
   servicos, qualificacoes, atende, whatsapp, endereco, localidade_id,
   bairros_atendidos, latitude, longitude, mostrar_no_mapa,
   status, verificado, aceite_lgpd_versao)
select '[DEMO] ' || d.nome, d.comercial, d.mei, d.profissao, d.destaque, d.sobre, c.id,
       d.servicos, d.qualificacoes, d.atende, d.whatsapp, d.endereco, l.id,
       d.bairros, d.lat, d.lng, true,
       'APROVADO', d.verificado, public.versao_termo_vigente()
  from (values
    -- ───────────── ELÉTRICA ─────────────
    ('José Ferreira da Silva', 'Zé Elétrica', true, 'Eletricista',
     'Atendo emergências 24 horas',
     'Trabalho com elétrica residencial e comercial há mais de 15 anos. Faço desde a troca de uma tomada até a instalação completa de quadro de energia, sempre com material de qualidade e garantia no serviço.',
     'eletrica', array['Instalação de tomadas e interruptores','Troca de disjuntor e quadro de energia','Instalação de chuveiro e ventilador','Curto-circuito e fiação'],
     array['Curso de eletricista predial (SENAI)','NR-10 em dia','15 anos de experiência'], array['Casas','Comércios'],
     '5588991010001', 'Rua Coronel Pinheiro, 120, Centro, Acopiara-CE', 'Centro',
     array['Centro','Vila Aroeira','São Sebastião','Cohab'], -6.0897, -39.4478, true),
    ('Marcos Vinícius Teles', 'MV Instalações Elétricas', true, 'Eletricista',
     'Orçamento sem compromisso',
     'Especialista em instalação de ar-condicionado, ventiladores de teto e iluminação de LED. Atendo com hora marcada e deixo tudo limpo no final.',
     'eletrica', array['Instalação de chuveiro e ventilador','Iluminação de LED','Instalação de ar-condicionado','Instalação de tomadas e interruptores'],
     array['Técnico em eletrotécnica','Instalador certificado de ar-condicionado'], array['Casas','Comércios'],
     '5588991010002', 'Rua Santa Luzia, 45, Cohab, Acopiara-CE', 'Cohab',
     array['Cohab','Centro','Vila Nova','Alto da Esperança'], -6.0897, -39.4408, false),
    ('Damião Pereira Gomes', 'Damião Energia Rural', false, 'Eletricista rural',
     'Atendo sítios e zona rural',
     'Cuido da parte elétrica de sítios e fazendas: bombas d''água, cercas elétricas, quadros e aterramento. Vou até onde for preciso.',
     'eletrica', array['Bomba d''água e motores','Cerca elétrica','Aterramento','Troca de disjuntor e quadro de energia'],
     array['Experiência em instalações rurais','Mais de 10 anos de trabalho'], array['Casas','Zona rural'],
     '5588991010003', 'Rua da Capela, 8, Moreira, Acopiara-CE', 'Moreira',
     array['Moreira','Paraíso','Vila Aroeira'], -6.079, -39.4628, false),

    -- ───────────── CONSTRUÇÃO ─────────────
    ('Raimundo Nonato Costa', 'Raimundo Pedreiro', false, 'Pedreiro',
     'Reformas e construções do começo ao fim',
     'Faço construção, reforma, muro, laje, reboco e acabamento. Trabalho com equipe pequena e cumpro o prazo combinado. Peça uma visita para orçar.',
     'construcao', array['Pedreiro','Reboco e acabamento','Muros e calçadas','Instalação de piso e revestimento'],
     array['Mais de 20 anos na construção civil','Mestre de obras'], array['Casas','Comércios'],
     '5588991010004', 'Rua Vereador Antônio Alves, 310, Vila Aroeira, Acopiara-CE', 'Vila Aroeira',
     array['Vila Aroeira','Centro','Moreira','São Sebastião'], -6.09, -39.463, true),
    ('Edilson Barros Nogueira', 'Edilson Pinturas', true, 'Pintor',
     'Pintura residencial com acabamento fino',
     'Pintura interna e externa, textura, grafiato e massa corrida. Ajudo a escolher as cores e entrego a casa pronta, com chão e móveis protegidos.',
     'construcao', array['Pintura','Textura e grafiato','Massa corrida','Pintura de portões e grades'],
     array['Curso de pintura predial','Cliente satisfeito: mais de 200 casas pintadas'], array['Casas','Comércios'],
     '5588991010005', 'Rua São José, 77, São Sebastião, Acopiara-CE', 'São Sebastião',
     array['São Sebastião','Centro','Paraíso','Cohab'], -6.079, -39.441, false),
    ('Francisco Wellington Lima', 'Welington Pisos e Revestimentos', true, 'Azulejista',
     'Assentamento de piso e porcelanato',
     'Assento piso, porcelanato, cerâmica e azulejo com nível e alinhamento perfeitos. Também faço rejunte e troca de pisos quebrados.',
     'construcao', array['Instalação de piso e revestimento','Porcelanato','Azulejo e rejunte','Contrapiso'],
     array['12 anos de experiência','Especialista em porcelanato'], array['Casas','Comércios'],
     '5588991010006', 'Travessa do Comércio, 22, Vila Nova, Acopiara-CE', 'Vila Nova',
     array['Vila Nova','Centro','Vila Aroeira'], -6.101, -39.463, false),
    ('Gilvan Sousa Araújo', 'Gilvan Serralheria', true, 'Serralheiro',
     'Portões, grades e estruturas metálicas',
     'Fabrico e instalo portões, grades, janelas, coberturas e estruturas de ferro e alumínio, sob medida. Faço também a solda de consertos.',
     'construcao', array['Portões e grades','Janelas de ferro e alumínio','Coberturas metálicas','Solda e consertos'],
     array['Soldador qualificado','Trabalho sob medida'], array['Casas','Comércios','Zona rural'],
     '5588991010007', 'Rua Industrial, 410, Alto da Esperança, Acopiara-CE', 'Alto da Esperança',
     array['Alto da Esperança','Cohab','Centro','Moreira'], -6.101, -39.452, true),

    -- ───────────── REPAROS ─────────────
    ('Antônio Carlos Lima', 'Toinho Encanador', true, 'Encanador',
     'Vazamento? Me chama.',
     'Resolvo vazamentos, entupimentos, troca de torneiras, registros e caixa d''água. Uso detector de vazamento para achar o problema sem quebrar a parede à toa.',
     'reparos', array['Encanamento e vazamentos','Desentupimento','Troca de torneiras e registros','Limpeza e instalação de caixa d''água'],
     array['Curso de hidráulica predial','Atendimento no mesmo dia'], array['Casas','Comércios'],
     '5588991010008', 'Rua Padre Cícero, 188, Centro, Acopiara-CE', 'Centro',
     array['Centro','Vila Aroeira','São Sebastião','Cohab','Vila Nova'], -6.094, -39.4482, true),
    ('Luciano Mendes Barreto', 'Luciano Montador de Móveis', true, 'Montador de móveis',
     'Monto e desmonto sem arranhar',
     'Monto guarda-roupas, cozinhas planejadas, racks, camas e estantes de qualquer marca. Também faço pequenos reparos em móveis e ajustes de portas e gavetas.',
     'reparos', array['Montagem de móveis','Desmontagem e mudança','Ajuste de portas e gavetas','Instalação de prateleiras e nichos'],
     array['8 anos de experiência','Montagem com garantia'], array['Casas','Comércios'],
     '5588991010009', 'Rua das Flores, 59, Paraíso, Acopiara-CE', 'Paraíso',
     array['Paraíso','Centro','São Sebastião','Moreira'], -6.079, -39.4522, false),
    ('Sebastião Nunes Rocha', 'Tião Refrigeração', true, 'Técnico em refrigeração',
     'Geladeira e ar-condicionado com garantia',
     'Conserto de geladeira, freezer, ar-condicionado e máquina de lavar. Diagnóstico honesto: se não compensa consertar, eu aviso.',
     'reparos', array['Conserto de eletrodomésticos','Conserto de geladeira e freezer','Manutenção de ar-condicionado','Máquina de lavar'],
     array['Técnico em refrigeração (SENAI)','Garantia de 90 dias'], array['Casas','Comércios'],
     '5588991010010', 'Rua Boa Vista, 301, Cohab, Acopiara-CE', 'Cohab',
     array['Cohab','Centro','Alto da Esperança','Vila Nova'], -6.0935, -39.4375, true),
    ('Joaquim Alves Bezerra', 'Quim Chaveiro 24h', false, 'Chaveiro',
     'Abertura de portas e cópias de chaves',
     'Abro portas e carros, faço cópia de chaves, troco fechaduras e instalo tetra-chave. Atendimento rápido, inclusive à noite.',
     'reparos', array['Abertura de portas','Cópia de chaves','Troca de fechaduras','Instalação de tetra-chave'],
     array['Atendimento 24 horas','Mais de 10 anos de experiência'], array['Casas','Comércios'],
     '5588991010011', 'Avenida Raimundo Girão, 12, Centro, Acopiara-CE', 'Centro',
     array['Centro','Vila Aroeira','São Sebastião','Cohab','Vila Nova','Paraíso'], -6.0895, -39.4528, false),

    -- ───────────── LIMPEZA E JARDIM ─────────────
    ('Maria das Graças Pinheiro', 'Graça Faxinas', true, 'Diarista',
     'Faxina completa e organizada',
     'Faço faxina residencial e pós-obra, limpeza de vidros e de estofados. Levo meus próprios produtos, se preferir. Pontualidade e capricho.',
     'limpeza-e-jardim', array['Faxina residencial','Faxina pós-obra','Limpeza de vidros','Limpeza de sofá e estofados'],
     array['10 anos de experiência','Referências de clientes'], array['Casas','Comércios'],
     '5588991010012', 'Rua Santo Antônio, 94, São Sebastião, Acopiara-CE', 'São Sebastião',
     array['São Sebastião','Centro','Paraíso','Cohab'], -6.0825, -39.4372, true),
    ('Carlos Eduardo Mendes', 'Carlinhos Jardinagem', true, 'Jardineiro',
     'Jardim bonito o ano todo',
     'Poda, corte de grama, plantio, adubação e manutenção de jardins e quintais. Também retiro entulho de folhas e galhos.',
     'limpeza-e-jardim', array['Jardinagem e poda','Corte de grama','Plantio e adubação','Retirada de galhos e entulho'],
     array['Curso de paisagismo básico','Atendo mensalmente com contrato'], array['Casas','Comércios','Zona rural'],
     '5588991010013', 'Rua do Sol, 140, Vila Nova, Acopiara-CE', 'Vila Nova',
     array['Vila Nova','Centro','Vila Aroeira','Moreira'], -6.1042, -39.4592, false),
    ('Terezinha Gomes de Freitas', 'Tê Lavanderia Doméstica', false, 'Lavadeira e passadeira',
     'Roupas lavadas e passadas com carinho',
     'Lavo e passo roupas do dia a dia, de cama e mesa, e cuido de peças delicadas. Busco e entrego em casa.',
     'limpeza-e-jardim', array['Lavagem de roupas','Passadoria','Roupas de cama e mesa','Busca e entrega'],
     array['Entrega em até 48 horas'], array['Casas'],
     '5588991010014', 'Rua Nova, 17, Moreira, Acopiara-CE', 'Moreira',
     array['Moreira','Centro','Vila Aroeira'], -6.0825, -39.459, false),

    -- ───────────── BELEZA E MODA ─────────────
    ('Maria de Fátima Souza', 'Fátima Nails', true, 'Manicure e pedicure',
     'Unhas em gel e esmaltação em gel',
     'Manicure, pedicure, alongamento em gel e fibra, nail art e spa dos pés. Atendo no meu espaço e também em domicílio, com material esterilizado.',
     'beleza-e-moda', array['Manicure e pedicure','Alongamento de unhas em gel','Nail art','Spa dos pés'],
     array['Curso de nail designer','Material esterilizado em autoclave'], array['Casas'],
     '5588991010015', 'Rua Rio Branco, 63, Centro, Acopiara-CE', 'Centro',
     array['Centro','Cohab','São Sebastião'], -6.0942, -39.4524, true),
    ('Josefa Lima Rodrigues', 'Josy Cabelos', true, 'Cabeleireira',
     'Corte, cor e escova progressiva',
     'Corte feminino e masculino, coloração, mechas, hidratação e escova progressiva. Atendo com hora marcada, no salão ou em casa.',
     'beleza-e-moda', array['Cabeleireiro','Coloração e mechas','Escova e progressiva','Hidratação e tratamento capilar'],
     array['Curso de colorimetria','8 anos de salão'], array['Casas'],
     '5588991010016', 'Rua Dom Pedro II, 205, Vila Aroeira, Acopiara-CE', 'Vila Aroeira',
     array['Vila Aroeira','Centro','Moreira','Vila Nova'], -6.093, -39.459, false),
    ('Luiza Martins Cavalcante', 'Lu Costura e Ajustes', true, 'Costureira',
     'Ajustes no mesmo dia',
     'Barras, ajustes, consertos de zíper e roupas sob medida. Também faço fantasias, uniformes e cortinas.',
     'beleza-e-moda', array['Costura e ajustes','Barra e conserto de zíper','Roupas sob medida','Cortinas e uniformes'],
     array['Costureira há 18 anos','Prazo cumprido'], array['Casas','Comércios'],
     '5588991010017', 'Rua Joaquim Távora, 31, Paraíso, Acopiara-CE', 'Paraíso',
     array['Paraíso','Centro','São Sebastião'], -6.0822, -39.448, true),
    ('Rafael Henrique Duarte', 'Rafa Barber', true, 'Barbeiro',
     'Corte na régua, barba e sobrancelha',
     'Corte masculino, degradê, barba, pigmentação e sobrancelha. Ambiente tranquilo, atendimento com hora marcada.',
     'beleza-e-moda', array['Corte masculino','Barba e bigode','Degradê','Sobrancelha masculina'],
     array['Curso de barbeiro profissional'], array['Casas'],
     '5588991010018', 'Rua Coronel Mendes, 7, Cohab, Acopiara-CE', 'Cohab',
     array['Cohab','Centro','Alto da Esperança'], -6.0902, -39.4355, false),

    -- ───────────── ALIMENTAÇÃO ─────────────
    ('Francisca Alves da Costa', 'Doces da Chica', true, 'Confeiteira',
     'Bolos sob encomenda para toda ocasião',
     'Bolos decorados, doces finos, brigadeiros gourmet e tortas para aniversários, casamentos e eventos. Faço sob encomenda, com 3 dias de antecedência.',
     'alimentacao', array['Bolos e confeitaria','Doces finos para festas','Tortas','Bolos de pote'],
     array['Curso de confeitaria','Alvará sanitário em dia'], array['Casas','Comércios'],
     '5588991010019', 'Rua Santa Rita, 80, Vila Nova, Acopiara-CE', 'Vila Nova',
     array['Vila Nova','Centro','Vila Aroeira','Cohab'], -6.1045, -39.4632, true),
    ('Raimunda Nonata Bezerra', 'Salgados da Dona Raimunda', false, 'Salgadeira',
     'Salgados para festas e eventos',
     'Coxinha, empada, pastel, quibe e mini salgados em cento. Entrego quentinho no local da festa. Peça com 2 dias de antecedência.',
     'alimentacao', array['Salgados para festas','Coxinhas e empadas','Mini salgados em cento','Entrega no local'],
     array['Mais de 12 anos de cozinha','Receita de família'], array['Casas','Comércios'],
     '5588991010020', 'Rua do Mercado, 26, São Sebastião, Acopiara-CE', 'São Sebastião',
     array['São Sebastião','Centro','Paraíso','Moreira'], -6.0795, -39.4365, false),
    ('Antônia Claudia Oliveira', 'Claudia Marmitas Fit', true, 'Cozinheira de marmitas',
     'Marmitas saudáveis entregues em casa',
     'Marmitas caseiras e fit, com cardápio da semana. Entrego no almoço, no trabalho ou em casa. Planos semanais com desconto.',
     'alimentacao', array['Marmitas caseiras','Marmitas fit','Planos semanais','Entrega em domicílio'],
     array['Curso de nutrição básica','Manipulação de alimentos'], array['Casas','Comércios'],
     '5588991010021', 'Rua Getúlio Vargas, 133, Alto da Esperança, Acopiara-CE', 'Alto da Esperança',
     array['Alto da Esperança','Cohab','Centro'], -6.1045, -39.4482, false),

    -- ───────────── DIGITAL ─────────────
    ('Ana Paula Rocha Menezes', 'AP Design e Social Media', true, 'Designer gráfica',
     'Logo, cartão e artes para redes sociais',
     'Crio logomarcas, identidade visual, cartões, cardápios e artes para Instagram. Entrego os arquivos editáveis e acompanho a sua primeira semana de postagens.',
     'digital', array['Design gráfico','Logomarca e identidade visual','Artes para redes sociais','Cardápios e cartões'],
     array['Graduada em design','Portfólio com 80 marcas'], array['Comércios'],
     '5588991010022', 'Rua Marechal Deodoro, 55, Centro, Acopiara-CE', 'Centro',
     array['Centro','Vila Aroeira','São Sebastião','Cohab','Vila Nova','Paraíso','Moreira','Alto da Esperança'], -6.0918, -39.4502, true),
    ('Thiago Santos Ribeiro', 'Thiago Celulares e Informática', true, 'Técnico de celulares e computadores',
     'Troca de tela, bateria e formatação',
     'Conserto de celulares e notebooks: troca de tela, bateria e conector, formatação, remoção de vírus e instalação de programas. Orçamento na hora.',
     'digital', array['Manutenção de celular e computador','Troca de tela e bateria','Formatação e vírus','Instalação de programas'],
     array['Técnico em informática','Garantia de 60 dias'], array['Casas','Comércios'],
     '5588991010023', 'Rua Clóvis Beviláqua, 98, Vila Aroeira, Acopiara-CE', 'Vila Aroeira',
     array['Vila Aroeira','Centro','Moreira','São Sebastião'], -6.0938, -39.4635, true),
    ('Beatriz Lopes Andrade', 'Bia Fotografia', true, 'Fotógrafa',
     'Fotos de eventos, produtos e ensaios',
     'Cobertura de aniversários e casamentos, fotos de produtos para lojas e ensaios. Entrego as fotos tratadas em até 7 dias.',
     'digital', array['Fotografia de eventos','Fotos de produtos','Ensaios','Edição e tratamento de imagens'],
     array['Curso de fotografia','Equipamento profissional'], array['Casas','Comércios'],
     '5588991010024', 'Rua Humberto de Campos, 14, Paraíso, Acopiara-CE', 'Paraíso',
     array['Paraíso','Centro','São Sebastião','Cohab','Vila Nova'], -6.0785, -39.4468, false)
  ) as d (nome, comercial, mei, profissao, destaque, sobre, slug, servicos, qualificacoes, atende,
          whatsapp, endereco, bairro, bairros, lat, lng, verificado)
  join public.categorias c on c.slug = d.slug
  join public.localidades l on l.nome = d.bairro;

commit;

-- Conferência: deve contar 24.
-- select count(*) from public.prestadores where nome_completo like '[DEMO]%' and status = 'APROVADO';

-- =============================================================================
-- LIMPEZA — apaga os 24 profissionais fictícios:
--
-- delete from public.prestadores where nome_completo like '[DEMO]%';
-- =============================================================================
