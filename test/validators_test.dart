import 'package:flutter_test/flutter_test.dart';
import 'package:menuflow_flutter/utils/validators.dart';

void main() {
  group('Validadores de cadastro', () {
    test('aceita um e-mail com formato válido', () {
      expect(Validators.email('contato@restaurante.com'), isNull);
    });

    test('rejeita e-mail sem domínio', () {
      expect(Validators.email('contato@restaurante'), isNotNull);
    });

    test('exige uma senha com pelo menos oito caracteres', () {
      expect(Validators.password('senha123'), isNull);
      expect(Validators.password('senha'), isNotNull);
    });

    test('exige um nome de restaurante', () {
      expect(Validators.restaurantName('Cantina Central'), isNull);
      expect(Validators.restaurantName(' '), isNotNull);
    });

    test('valida os dígitos verificadores de CPF e CNPJ', () {
      expect(Validators.cpf('529.982.247-25'), isNull);
      expect(Validators.cpf('111.111.111-11'), isNotNull);
      expect(Validators.cnpj('11.222.333/0001-81'), isNull);
      expect(Validators.cnpj('11.222.333/0001-80'), isNotNull);
    });
  });
}
