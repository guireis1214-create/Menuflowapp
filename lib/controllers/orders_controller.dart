import 'package:flutter/foundation.dart';
import '../models/order_model.dart';
import '../services/api_service.dart';
import 'base_controller.dart';

class OrdersController extends ChangeNotifier with SafeNotifier {
  final _api = ApiService.instance;
  List<OrderModel> items = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final d = await _api.get('/orders') as List;
      items = [for (final e in d) OrderModel.fromJson(e as Map<String, dynamic>)];
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> create(OrderModel o) async {
    await _api.post('/orders', o.toJson());
    await load();
  }

  Future<void> setStatus(int id, String status) async {
    await _api.patch('/orders/$id/status', {'status': status});
    await load();
  }
}
