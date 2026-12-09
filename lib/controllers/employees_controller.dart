import 'package:flutter/foundation.dart';
import '../models/employee.dart';
import '../services/api_service.dart';
import 'base_controller.dart';

class EmployeesController extends ChangeNotifier with SafeNotifier {
  final _api = ApiService.instance;
  List<Employee> items = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final d = await _api.get('/employees') as List;
      items = [for (final e in d) Employee.fromJson(e as Map<String, dynamic>)];
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> save(Employee e, {int? id}) async {
    if (id == null) {
      await _api.post('/employees', e.toJson());
    } else {
      await _api.put('/employees/$id', e.toJson());
    }
    await load();
  }
}
