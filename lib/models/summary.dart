import 'json_utils.dart';

/// Números do dashboard (GET /api/dashboard)
class DashboardData {
  final double sales;
  final int openOrders, lowStock, activeEmployees;
  DashboardData({this.sales = 0, this.openOrders = 0, this.lowStock = 0, this.activeEmployees = 0});

  factory DashboardData.fromJson(Map<String, dynamic> j) => DashboardData(
        sales: asDouble(j['sales']),
        openOrders: asInt(j['open_orders']),
        lowStock: asInt(j['low_stock']),
        activeEmployees: asInt(j['active_employees']),
      );
}

class LabelTotal {
  final String label;
  final double total;
  LabelTotal(this.label, this.total);
}

/// Relatório financeiro (GET /api/reports)
class ReportData {
  final double sales, expenses, result, averageTicket;
  final int paymentsCount;
  final List<LabelTotal> byMethod, byCategory;

  ReportData({this.sales = 0, this.expenses = 0, this.result = 0, this.averageTicket = 0, this.paymentsCount = 0, this.byMethod = const [], this.byCategory = const []});

  factory ReportData.fromJson(Map<String, dynamic> j) => ReportData(
        sales: asDouble(j['sales']),
        expenses: asDouble(j['expenses']),
        result: asDouble(j['result']),
        averageTicket: asDouble(j['average_ticket']),
        paymentsCount: asInt(j['payments_count']),
        byMethod: [for (final x in (j['by_method'] as List? ?? [])) LabelTotal(asString(x['method']), asDouble(x['total']))],
        byCategory: [for (final x in (j['by_category'] as List? ?? [])) LabelTotal(asString(x['category']), asDouble(x['total']))],
      );
}
