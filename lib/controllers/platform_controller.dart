import 'package:flutter/foundation.dart';
import '../models/restaurant.dart';
import '../services/api_service.dart';
import 'base_controller.dart';

/// Painel do administrador geral: aprovar, rejeitar e suspender restaurantes.
class PlatformController extends ChangeNotifier with SafeNotifier {
  final _api = ApiService.instance;
  List<PlatformRestaurant> items = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final d = await _api.get('/platform/restaurants') as List;
      items = [for (final e in d) PlatformRestaurant.fromJson(e as Map<String, dynamic>)];
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> setStatus(int id, String status, String note) async {
    await _api.patch('/platform/restaurants/$id', {'status': status, 'note': note});
    await load();
  }
}
