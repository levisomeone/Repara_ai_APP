import 'package:flutter/material.dart';

import '../theme.dart';

/// Explica, em linguagem simples, o que acontece com os dados de quem cria conta.
/// Segue as regras do app: o CPF/CNPJ e o endereço nunca aparecem no catálogo
/// público e só viram perfil público se a pessoa decidir ser prestadora.
Future<void> mostrarTermoConta(BuildContext context) {
  Widget titulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(t, style: ts(14, weight: FontWeight.w700, lineHeight: 20)),
      );
  Widget texto(String t) => Text(t, style: ts(13, color: AppColors.secondary, lineHeight: 20));

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.white,
      title: Text('Termos de privacidade', style: ts(16, weight: FontWeight.w700)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            texto('Ao criar sua conta no Repara aí!, você autoriza o tratamento dos seus dados '
                'pessoais conforme a Lei nº 13.709/2018 (LGPD), nos termos abaixo.'),
            titulo('1. Dados que pedimos'),
            texto('Nome completo, CPF ou CNPJ, endereço e senha. A senha é protegida e '
                'nunca fica visível para a equipe.'),
            titulo('2. Para que usamos'),
            texto('Apenas para criar e identificar o seu perfil, permitir que você entre no app '
                'e, se você decidir se tornar prestador, analisar o seu cadastro antes de '
                'publicá-lo.'),
            titulo('3. O que fica público'),
            texto('Nada, só por criar a conta. O CPF/CNPJ, o endereço e a sua localização exata '
                'nunca aparecem no catálogo. Só se você completar o perfil de prestador e ele '
                'for aprovado, aparecem nome, foto, profissão, serviços, bairro e WhatsApp, '
                'e nesse momento pedimos um novo aceite.'),
            titulo('4. Quem analisa'),
            texto('A equipe do Repara aí! analisa os cadastros de prestadores e pode recusar ou '
                'desativar perfis que descumpram as regras da plataforma.'),
            titulo('5. Seus direitos'),
            texto('Você pode consultar, corrigir, pausar ou excluir o seu perfil pelo próprio '
                'aplicativo e retirar este consentimento quando quiser. A exclusão remove o '
                'seu perfil do catálogo.'),
            titulo('6. Registro'),
            texto('Guardamos a data e a versão do termo que você aceitou, como prova do consentimento.'),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Fechar')),
      ],
    ),
  );
}
