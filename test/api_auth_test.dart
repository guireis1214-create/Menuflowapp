import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:menuflow/controllers/auth_controller.dart';
import 'package:menuflow/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, int status) => http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiService.instance.token = null;
    ApiService.instance.baseUrl = 'http://teste';
  });

  test('ApiService converte erro com campos em ApiException', () async {
    ApiService.instance.client = MockClient((_) async => _json({'detail': {'message': 'Confira os campos.', 'fields': {'cnpj': 'CNPJ inválido.'}}}, 422));
    try {
      await ApiService.instance.post('/register', {});
      fail('deveria lançar');
    } on ApiException catch (e) {
      expect(e.status, 422);
      expect(e.fields['cnpj'], 'CNPJ inválido.');
    }
  });

  test('ApiService lê erro em texto simples (acentos preservados)', () async {
    ApiService.instance.client = MockClient((_) async => _json({'detail': 'E-mail ou senha inválidos.'}, 401));
    expect(() => ApiService.instance.post('/login', {}), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'E-mail ou senha inválidos.')));
  });

  test('login guarda o token e o perfil; logout limpa', () async {
    ApiService.instance.client = MockClient((req) async {
      expect(req.url.path, '/api/login');
      return _json({'ok': true, 'role': 'admin', 'user': 'Maria', 'restaurant': 'Bar do Zé', 'token': 'abc.def'}, 200);
    });
    final auth = AuthController();
    await auth.login('maria@teste.com', 'Senha1234');
    expect(auth.loggedIn, isTrue);
    expect(auth.isPlatform, isFalse);
    expect(auth.restaurantName, 'Bar do Zé');
    expect(ApiService.instance.token, 'abc.def');
    await auth.logout();
    expect(auth.loggedIn, isFalse);
  });

  test('login do administrador geral reconhece o papel platform', () async {
    ApiService.instance.client = MockClient((_) async => _json({'ok': true, 'role': 'platform', 'user': 'Administrador MenuFlow', 'token': 't'}, 200));
    final auth = AuthController();
    await auth.login('admin@x.com', 'senha');
    expect(auth.isPlatform, isTrue);
  });
}
