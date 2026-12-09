import '../services/database_service.dart';

class DataController {
  DataController(this._database);
  final DatabaseService _database;

  Future<List<Map<String, Object?>>> load(String section, int restaurantId) =>
      _database.list(section, restaurantId);
  Future<int> count(String section, int restaurantId) =>
      _database.count(section, restaurantId);
  Future<void> save(
    String section,
    int restaurantId,
    Map<String, Object?> values, {
    int? id,
  }) =>
      _database.save(section, restaurantId, values, id: id);
  Future<void> delete(String section, int restaurantId, int id) =>
      _database.remove(section, restaurantId, id);
  Future<double> orderTotal(int restaurantId) async {
    final orders = await _database.list('orders', restaurantId);
    return orders.fold<double>(
      0,
      (total, row) => total + (row['total'] as num).toDouble(),
    );
  }
}
