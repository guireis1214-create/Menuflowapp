import 'package:flutter/foundation.dart';
import '../models/order_model.dart';
import '../models/payment.dart';
import '../models/summary.dart';
import '../services/api_service.dart';
import 'base_controller.dart';

/// Dashboard, caixa (pagamentos) e relatórios usam os mesmos números financeiros.
class FinanceController extends ChangeNotifier with SafeNotifier {
  final _api = ApiService.instance;
  DashboardData dashboard = DashboardData();
  ReportData report = ReportData();
  List<Payment> payments = [];
  List<OrderModel> recentOrders = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await Future.wait([_api.get('/dashboard'), _api.get('/reports'), _api.get('/payments'), _api.get('/orders')]);
      dashboard = DashboardData.fromJson(r[0] as Map<String, dynamic>);
      report = ReportData.fromJson(r[1] as Map<String, dynamic>);
      payments = [for (final e in r[2] as List) Payment.fromJson(e as Map<String, dynamic>)];
      recentOrders = [for (final e in r[3] as List) OrderModel.fromJson(e as Map<String, dynamic>)];
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> addPayment(Payment p) async {
    await _api.post('/payments', p.toJson());
    await load();
  }

  Future<void> addExpense(String description, double amount) async {
    await _api.post('/expenses', {'description': description, 'amount': amount});
    await load();
  }
}
