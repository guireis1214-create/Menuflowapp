import 'package:flutter/foundation.dart';
import '../models/stock_item.dart';
import '../services/api_service.dart';
import 'base_controller.dart';

class StockController extends ChangeNotifier with SafeNotifier {
  final _api = ApiService.instance;
  List<StockItem> items = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final d = await _api.get('/stock') as List;
      items = [for (final e in d) StockItem.fromJson(e as Map<String, dynamic>)];
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> save(StockItem s, {int? id}) async {
    if (id == null) {
      await _api.post('/stock', s.toJson());
    } else {
      await _api.put('/stock/$id', s.toJson());
    }
    await load();
  }

  /// kind: "Entrada" ou "Saída"
  Future<void> move(int stockId, String kind, double quantity, String note) async {
    await _api.post('/stock/movements', {'stock_id': stockId, 'kind': kind, 'quantity': quantity, 'note': note});
    await load();
  }
}
