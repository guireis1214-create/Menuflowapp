import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../utils/demo_account.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final file = p.join(await getDatabasesPath(), 'menuflow.db');
    _database = await openDatabase(
      file,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(
          '''CREATE TABLE restaurants(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, password_salt TEXT NOT NULL, cnpj TEXT NOT NULL UNIQUE, cpf TEXT NOT NULL UNIQUE, phone TEXT NOT NULL DEFAULT '', address TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'Aprovado')''',
        );
        await db.execute(
          '''CREATE TABLE products(id INTEGER PRIMARY KEY AUTOINCREMENT, restaurant_id INTEGER NOT NULL, name TEXT NOT NULL, category TEXT NOT NULL, price REAL NOT NULL, description TEXT NOT NULL DEFAULT '', available INTEGER NOT NULL DEFAULT 1)''',
        );
        await db.execute(
          '''CREATE TABLE stock(id INTEGER PRIMARY KEY AUTOINCREMENT, restaurant_id INTEGER NOT NULL, name TEXT NOT NULL, quantity REAL NOT NULL DEFAULT 0, minimum REAL NOT NULL DEFAULT 0, expiry TEXT NOT NULL DEFAULT '')''',
        );
        await db.execute(
          '''CREATE TABLE employees(id INTEGER PRIMARY KEY AUTOINCREMENT, restaurant_id INTEGER NOT NULL, name TEXT NOT NULL, role TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '', shift TEXT NOT NULL DEFAULT 'Integral')''',
        );
        await db.execute(
          '''CREATE TABLE orders(id INTEGER PRIMARY KEY AUTOINCREMENT, restaurant_id INTEGER NOT NULL, customer TEXT NOT NULL, items TEXT NOT NULL, total REAL NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'Aguardando', created_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, restaurant_id INTEGER NOT NULL, description TEXT NOT NULL, amount REAL NOT NULL, created_at TEXT NOT NULL)''',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE restaurants ADD COLUMN cnpj TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE restaurants ADD COLUMN cpf TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE restaurants ADD COLUMN phone TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE restaurants ADD COLUMN address TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
    return _database!;
  }

  Future<void> ensureDemoAccount() async {
    final db = await database;
    final rows = await db.query(
      'restaurants',
      where: 'email = ?',
      whereArgs: [DemoAccount.email],
      limit: 1,
    );
    if (rows.isNotEmpty) return;
    await db.insert('restaurants', {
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
  }

  String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt$password')).toString();
  Future<int> register(
    String name,
    String email,
    String password, {
    required String cnpj,
    required String cpf,
    String phone = '',
    String address = '',
  }) async {
    final salt = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    return (await database).insert('restaurants', {
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'password_hash': _hash(salt, password),
      'password_salt': salt,
      'cnpj': cnpj.replaceAll(RegExp(r'\D'), ''),
      'cpf': cpf.replaceAll(RegExp(r'\D'), ''),
      'phone': phone.trim(),
      'address': address.trim(),
      'status': 'Aprovado',
    });
  }

  Future<Map<String, Object?>?> login(String email, String password) async {
    final rows = await (await database).query(
      'restaurants',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return row['password_hash'] ==
            _hash(row['password_salt'] as String, password)
        ? row
        : null;
  }

  Future<bool> resetPassword(String email, String newPassword) async {
    final db = await database;
    final rows = await db.query(
      'restaurants',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final salt = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    await db.update(
      'restaurants',
      {'password_hash': _hash(salt, newPassword), 'password_salt': salt},
      where: 'id = ?',
      whereArgs: [rows.first['id']],
    );
    return true;
  }

  Future<List<Map<String, Object?>>> list(
    String table,
    int restaurantId,
  ) async =>
      (await database).query(
        table,
        where: 'restaurant_id = ?',
        whereArgs: [restaurantId],
        orderBy: 'id DESC',
      );
  Future<void> save(
    String table,
    int restaurantId,
    Map<String, Object?> values, {
    int? id,
  }) async {
    final db = await database;
    if (id == null) {
      await db.insert(table, {...values, 'restaurant_id': restaurantId});
    } else {
      await db.update(
        table,
        values,
        where: 'id = ? AND restaurant_id = ?',
        whereArgs: [id, restaurantId],
      );
    }
  }

  Future<void> remove(String table, int restaurantId, int id) async =>
      (await database).delete(
        table,
        where: 'id = ? AND restaurant_id = ?',
        whereArgs: [id, restaurantId],
      );
  Future<int> count(String table, int restaurantId) async {
    final result = await (await database).rawQuery(
      'SELECT COUNT(*) AS total FROM $table WHERE restaurant_id = ?',
      [restaurantId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
