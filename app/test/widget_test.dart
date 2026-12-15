import 'package:flutter_test/flutter_test.dart';
import 'package:repara_ai/data/text_utils.dart';

void main() {
  test('CPF e CNPJ válidos e inválidos', () {
    expect(isValidCpfCnpj('529.982.247-25'), isTrue);
    expect(isValidCpfCnpj('111.111.111-11'), isFalse);
    expect(isValidCpfCnpj('11.222.333/0001-81'), isTrue);
    expect(isValidCpfCnpj('11.222.333/0001-80'), isFalse);
  });

  test('máscara de CPF/CNPJ', () {
    expect(formatCpfCnpj('52998224725'), '529.982.247-25');
    expect(formatCpfCnpj('11222333000181'), '11.222.333/0001-81');
    expect(formatCpfCnpj('1234'), '123.4');
  });

  test('busca sem acento', () {
    expect(normalize('Elétrica Construção'), 'eletrica construcao');
    expect(formatKm(0.5), '0,5');
    expect(formatKm(2), '2');
  });

  test('endereço em partes', () {
    final partes = parseAddress('Rua A, 10 | Perto da praça | Acopiara - CE');
    expect(partes.rua, 'Rua A, 10');
    expect(partes.cidade, 'Acopiara');
    expect(formatAddress(partes), 'Rua A, 10 | Perto da praça | Acopiara - CE');
  });
}
