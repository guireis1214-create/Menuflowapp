import 'dart:convert';
import 'dart:html' as html;
import 'dart:math';

import 'package:crypto/crypto.dart';
import '../utils/demo_account.dart';

// Versão simples para o navegador. Cada tabela é salva como uma lista JSON.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Future<void> ensureDemoAccount() async {
    final restaurants = _read('restaurants');
    if (restaurants.any((row) => row['email'] == DemoAccount.email)) return;
    restaurants.add({
      'id': _nextId(restaurants),
      'name': DemoAccount.restaurantName,
      'email': DemoAccount.email,
      'password_hash': _hash(DemoAccount.salt, DemoAccount.password),
      'password_salt': DemoAccount.salt,
      'cnpj': DemoAccount.cnpj,
      'cpf': DemoAccount.cpf,
      'phone': '',
      'address': '',
      'status': 'Aprovado',
    });
    _write('restaurants', restaurants);
  }

  String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt$password')).toString();

  List<Map<String, Object?>> _read(String table) {
    final text = html.window.localStorage['menuflow_$table'];
    if (text == null || text.isEmpty) return [];
    return (jsonDecode(text) as List)
        .map((row) => Map<String, Object?>.from(row as Map))
        .toList();
  }

  void _write(String table, List<Map<String, Object?>> rows) {
    html.window.localStorage['menuflow_$table'] = jsonEncode(rows);
  }

  int _nextId(List<Map<String, Object?>> rows) =>
      rows.isEmpty ? 1 : rows.map((row) => row['id'] as int).reduce(max) + 1;

  Future<int> register(
    String name,
    String email,
    String password, {
    required String cnpj,
    required String cpf,
    String phone = '',
    String address = '',
  }) async {
    final restaurants = _read('restaurants');
    final cleanEmail = email.trim().toLowerCase();
    final cleanCnpj = cnpj.replaceAll(RegExp(r'\D'), '');
    final cleanCpf = cpf.replaceAll(RegExp(r'\D'), '');
    if (restaurants.any((row) =>
        row['email'] == cleanEmail ||
        row['cnpj'] == cleanCnpj ||
        row['cpf'] == cleanCpf)) {
      throw StateError('E-mail, CNPJ ou CPF já cadastrado.');
    }
    final id = _nextId(restaurants);
    final salt = Random.secure().nextInt(1 << 32).toRadixString(16);
    restaurants.add({
      'id': id,
      'name': name.trim(),
      'email': cleanEmail,
      'password_hash': _hash(salt, password),
      'password_salt': salt,
      'cnpj': cleanCnpj,
      'cpf': cleanCpf,
      'phone': phone.trim(),
      'address': address.trim(),
      'status': 'Aprovado',
    });
    _write('restaurants', restaurants);
    return id;
  }

  Future<Map<String, Object?>?> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    for (final row in _read('restaurants')) {
      if (row['email'] == cleanEmail &&
          row['password_hash'] ==
              _hash(row['password_salt'] as String, password)) {
        return row;
      }
    }
    return null;
  }

  Future<bool> resetPassword(String email, String newPassword) async {
    final restaurants = _read('restaurants');
    final index = restaurants.indexWhere(
      (row) => row['email'] == email.trim().toLowerCase(),
    );
    if (index < 0) return false;
    final salt = Random.secure().nextInt(1 << 32).toRadixString(16);
    restaurants[index]['password_hash'] = _hash(salt, newPassword);
    restaurants[index]['password_salt'] = salt;
    _write('restaurants', restaurants);
    return true;
  }

  Future<List<Map<String, Object?>>> list(
    String table,
    int restaurantId,
  ) async =>
      _read(table).where((row) => row['restaurant_id'] == restaurantId).toList()
        ..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));

  Future<void> save(
    String table,
    int restaurantId,
    Map<String, Object?> values, {
    int? id,
  }) async {
    final rows = _read(table);
    if (id == null) {
      rows.add({...values, 'id': _nextId(rows), 'restaurant_id': restaurantId});
    } else {
      final index = rows.indexWhere(
        (row) => row['id'] == id && row['restaurant_id'] == restaurantId,
      );
      if (index < 0) return;
      rows[index] = {...rows[index], ...values};
    }
    _write(table, rows);
  }

  Future<void> remove(String table, int restaurantId, int id) async {
    final rows = _read(table)
      ..removeWhere(
        (row) => row['id'] == id && row['restaurant_id'] == restaurantId,
      );
    _write(table, rows);
  }

  Future<int> count(String table, int restaurantId) async =>
      _read(table).where((row) => row['restaurant_id'] == restaurantId).length;
}
