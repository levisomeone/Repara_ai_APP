import 'models.dart';

/// Uma rua de Acopiara usada na busca "Digitar minha localização".
///
/// ATENÇÃO: lista de DEMONSTRAÇÃO para a apresentação. Os nomes das ruas e as
/// posições são aproximados, não vêm de um mapa oficial. Cada rua fica a uns
/// 70 m de um profissional de teste (veja supabase/profissionais_demo.sql),
/// para que cada local digitado mostre um profissional diferente por perto.
class Rua {
  const Rua(this.nome, this.bairro, this.ponto);
  final String nome;
  final String bairro;
  final Ponto ponto;
}

const List<Rua> kRuasDemo = <Rua>[
  Rua('Rua Coronel Pinheiro', 'Centro', Ponto(-6.0892, -39.4474)),
  Rua('Rua Santa Luzia', 'Cohab', Ponto(-6.0902, -39.4404)),
  Rua('Rua da Capela', 'Moreira', Ponto(-6.0794, -39.4633)),
  Rua('Rua Vereador Antônio Alves', 'Vila Aroeira', Ponto(-6.0896, -39.4635)),
  Rua('Rua São José', 'São Sebastião', Ponto(-6.0785, -39.4406)),
  Rua('Travessa do Comércio', 'Vila Nova', Ponto(-6.1015, -39.4626)),
  Rua('Rua Industrial', 'Alto da Esperança', Ponto(-6.1014, -39.4525)),
  Rua('Rua Padre Cícero', 'Centro', Ponto(-6.0936, -39.4487)),
  Rua('Rua das Flores', 'Paraíso', Ponto(-6.0785, -39.4518)),
  Rua('Rua Boa Vista', 'Cohab', Ponto(-6.0940, -39.4371)),
  Rua('Avenida Raimundo Girão', 'Centro', Ponto(-6.0899, -39.4533)),
  Rua('Rua Santo Antônio', 'São Sebastião', Ponto(-6.0821, -39.4377)),
  Rua('Rua do Sol', 'Vila Nova', Ponto(-6.1037, -39.4588)),
  Rua('Rua Nova', 'Moreira', Ponto(-6.0830, -39.4586)),
  Rua('Rua Rio Branco', 'Centro', Ponto(-6.0946, -39.4529)),
  Rua('Rua Dom Pedro II', 'Vila Aroeira', Ponto(-6.0926, -39.4595)),
  Rua('Rua Joaquim Távora', 'Paraíso', Ponto(-6.0817, -39.4476)),
  Rua('Rua Coronel Mendes', 'Cohab', Ponto(-6.0907, -39.4351)),
  Rua('Rua Santa Rita', 'Vila Nova', Ponto(-6.1049, -39.4637)),
  Rua('Rua do Mercado', 'São Sebastião', Ponto(-6.0791, -39.4370)),
  Rua('Rua Getúlio Vargas', 'Alto da Esperança', Ponto(-6.1040, -39.4478)),
  Rua('Rua Marechal Deodoro', 'Centro', Ponto(-6.0923, -39.4498)),
  Rua('Rua Clóvis Beviláqua', 'Vila Aroeira', Ponto(-6.0942, -39.4640)),
  Rua('Rua Humberto de Campos', 'Paraíso', Ponto(-6.0781, -39.4473)),
];
