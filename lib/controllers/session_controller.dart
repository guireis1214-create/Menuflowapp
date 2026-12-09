import '../services/database_service.dart';

class SessionController {
  SessionController(this.database);
  final DatabaseService database;
  Map<String, Object?>? restaurant;
  int get restaurantId => restaurant?['id'] as int;
  String get restaurantName => restaurant?['name'] as String? ?? 'Restaurante';

  Future<void> initialize() => database.ensureDemoAccount();

  Future<String?> signIn(String email, String password) async {
    restaurant = await database.login(email, password);
    if (restaurant == null) return 'E-mail ou senha incorretos.';
    if (restaurant!['status'] != 'Aprovado') {
      restaurant = null;
      return 'Seu cadastro ainda está aguardando aprovação.';
    }
    return null;
  }

  Future<String?> signUp(
    String name,
    String email,
    String password, {
    required String cnpj,
    required String cpf,
    String phone = '',
    String address = '',
  }) async {
    try {
      await database.register(
        name,
        email,
        password,
        cnpj: cnpj,
        cpf: cpf,
        phone: phone,
        address: address,
      );
      return null;
    } catch (_) {
      return 'E-mail, CNPJ ou CPF já cadastrado.';
    }
  }
}
