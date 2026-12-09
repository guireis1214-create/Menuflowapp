import 'package:flutter/foundation.dart';
import '../models/product.dart';
import '../services/api_service.dart';
import 'base_controller.dart';

class ProductsController extends ChangeNotifier with SafeNotifier {
  final _api = ApiService.instance;
  List<Product> items = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final d = await _api.get('/products') as List;
      items = [for (final e in d) Product.fromJson(e as Map<String, dynamic>)];
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> save(Product p, {int? id}) async {
    if (id == null) {
      await _api.post('/products', p.toJson());
    } else {
      await _api.put('/products/$id', p.toJson());
    }
    await load();
  }

  Future<void> remove(int id) async {
    await _api.delete('/products/$id');
    await load();
  }
}
