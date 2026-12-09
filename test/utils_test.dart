import 'package:flutter_test/flutter_test.dart';
import 'package:menuflow/utils/formatters.dart';
import 'package:menuflow/utils/masks.dart';
import 'package:menuflow/utils/validators.dart';

void main() {
  group('CPF', () {
    test('aceita CPF válido', () => expect(cpfOk('529.982.247-25'), isTrue));
    test('rejeita dígito verificador errado', () => expect(cpfOk('529.982.247-24'), isFalse));
    test('rejeita sequência repetida', () => expect(cpfOk('111.111.111-11'), isFalse));
    test('rejeita tamanho errado', () => expect(cpfOk('123'), isFalse));
  });

  group('CNPJ', () {
    test('aceita CNPJ numérico válido', () => expect(cnpjOk('11.222.333/0001-81'), isTrue));
    test('aceita CNPJ alfanumérico válido', () => expect(cnpjOk('12.ABC.345/01DE-35'), isTrue));
    test('rejeita CNPJ errado', () => expect(cnpjOk('11.222.333/0001-82'), isFalse));
    test('rejeita sequência repetida', () => expect(cnpjOk('00000000000000'), isFalse));
  });

  group('CEP e e-mail', () {
    test('CEP válido', () => expect(cepOk('01310-100'), isTrue));
    test('CEP zerado é inválido', () => expect(cepOk('00000-000'), isFalse));
    test('e-mail válido', () => expect(emailOk('a@b.com'), isTrue));
    test('e-mail inválido', () => expect(emailOk('a@b'), isFalse));
  });

  group('Máscaras', () {
    test('CPF', () => expect(maskCpf('52998224725'), '529.982.247-25'));
    test('CPF ignora letras', () => expect(maskCpf('abc529'), '529'));
    test('CNPJ alfanumérico', () => expect(maskCnpj('12abc34501de35'), '12.ABC.345/01DE-35'));
    test('CEP', () => expect(maskCep('01310100'), '01310-100'));
    test('telefone fixo e celular', () {
      expect(maskPhone('8632221111'), '(86) 3222-1111');
      expect(maskPhone('86999991111'), '(86) 99999-1111');
    });
  });

  group('Formatação', () {
    test('money', () {
      expect(money(1234.5), 'R\$ 1.234,50');
      expect(money(0), 'R\$ 0,00');
      expect(money(-10), '-R\$ 10,00');
    });
    test('parseNumber aceita vírgula', () => expect(parseNumber('12,50'), 12.5));
    test('qty', () {
      expect(qty(5.0), '5');
      expect(qty(2.5), '2.5');
    });
  });
}
