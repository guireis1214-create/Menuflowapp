import 'dart:convert';
import 'package:http/http.dart' as http;

/// Consulta o ViaCEP. Devolve:
///  - mapa com o endereço quando achou;
///  - mapa vazio quando o CEP não existe;
///  - null quando o serviço está fora do ar (aí a pessoa preenche na mão).
class CepService {
  static Future<Map<String, String>?> lookup(String cep) async {
    try {
      final res = await http.get(Uri.parse('https://viacep.com.br/ws/$cep/json/')).timeout(const Duration(seconds: 5));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is! Map) return null;
      if (data['erro'] == true) return {};
      return {
        'street': '${data['logradouro'] ?? ''}',
        'district': '${data['bairro'] ?? ''}',
        'city': '${data['localidade'] ?? ''}',
        'state': '${data['uf'] ?? ''}',
      };
    } catch (_) {
      return null;
    }
  }
}
