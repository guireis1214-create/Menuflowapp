import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// Erro devolvido pela API (ou falta de conexão), já com mensagem em português.
class ApiException implements Exception {
  final String message;
  final int? status;
  final Map<String, String> fields; // erros por campo (ex.: {"cnpj": "CNPJ inválido."})
  final String? code;
  ApiException(this.message, {this.status, this.fields = const {}, this.code});

  @override
  String toString() => message;
}

/// Único ponto de contato com o backend (FastAPI). Guarda o token do login.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  http.Client client = http.Client(); // nos testes trocamos por um MockClient
  String? baseUrl; // se null usa AppConfig.apiUrl
  String? token;
  void Function()? onUnauthorized; // chamado quando o servidor diz que a sessão expirou

  Uri _uri(String path) => Uri.parse('${baseUrl ?? AppConfig.apiUrl}/api$path');

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body ?? {});
  Future<dynamic> put(String path, Object body) => _send('PUT', path, body: body);
  Future<dynamic> patch(String path, Object body) => _send('PATCH', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, {Object? body}) async {
    final req = http.Request(method, _uri(path));
    req.headers['Content-Type'] = 'application/json; charset=utf-8';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(await client.send(req).timeout(const Duration(seconds: 60)));
    } catch (_) {
      throw ApiException('Sem conexão com o servidor. Confira a internet e se a API está no ar.');
    }

    dynamic data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    // Erros do FastAPI: {"detail": "texto"} ou {"detail": {"message":..., "fields":{...}, "code":...}}
    final detail = data is Map ? data['detail'] : null;
    var message = 'Não foi possível concluir a operação.';
    var fields = <String, String>{};
    String? code;
    if (detail is String) {
      message = detail;
    } else if (detail is Map) {
      message = '${detail['message'] ?? message}';
      code = detail['code'] as String?;
      final f = detail['fields'];
      if (f is Map) fields = {for (final e in f.entries) '${e.key}': '${e.value}'};
    }
    if (res.statusCode == 401 && token != null && path != '/login') onUnauthorized?.call();
    throw ApiException(message, status: res.statusCode, fields: fields, code: code);
  }
}
