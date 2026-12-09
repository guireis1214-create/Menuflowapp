import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

/// Login, cadastro, recuperação de senha e sessão (guardada no aparelho/navegador).
class AuthController extends ChangeNotifier {
  final ApiService _api = ApiService.instance;

  bool ready = false;
  String? role; // 'restaurant' ou 'platform' (administrador geral)
  String userName = '';
  String restaurantName = '';

  bool get loggedIn => _api.token != null;
  bool get isPlatform => role == 'platform';

  AuthController() {
    _api.onUnauthorized = logout;
  }

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    _api.token = p.getString('token');
    role = p.getString('role');
    userName = p.getString('user') ?? '';
    restaurantName = p.getString('restaurant') ?? '';
    if (_api.token == null) role = null;
    ready = true;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final r = await _api.post('/login', {'username': email.trim(), 'password': password}) as Map;
    _api.token = r['token'] as String;
    role = r['role'] == 'platform' ? 'platform' : 'restaurant';
    userName = '${r['user'] ?? 'Administrador'}';
    restaurantName = '${r['restaurant'] ?? ''}';
    final p = await SharedPreferences.getInstance();
    await p.setString('token', _api.token!);
    await p.setString('role', role!);
    await p.setString('user', userName);
    await p.setString('restaurant', restaurantName);
    notifyListeners();
  }

  Future<void> logout() async {
    _api.token = null;
    role = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    await p.remove('role');
    await p.remove('user');
    await p.remove('restaurant');
    notifyListeners();
  }

  /// Cadastro de estabelecimento. Fica "Pendente" até o administrador geral aprovar.
  Future<String> register(Map<String, dynamic> data) async {
    final r = await _api.post('/register', data) as Map;
    return '${r['message']}';
  }

  /// Passo 1 da recuperação: pede o código por e-mail. Devolve (mensagem, dev_code).
  Future<({String message, String? devCode})> forgotPassword(String email) async {
    final r = await _api.post('/password/forgot', {'email': email.trim()}) as Map;
    return (message: '${r['message']}', devCode: r['dev_code'] as String?);
  }

  /// Passo 2: informa o código e a nova senha.
  Future<String> resetPassword(String email, String code, String password) async {
    final r = await _api.post('/password/reset', {'email': email.trim(), 'code': code, 'password': password}) as Map;
    return '${r['message']}';
  }
}
