import 'json_utils.dart';

class OrderModel {
  final int id;
  final String customer, items, status, createdAt;
  final double total;
  final int prepMinutes;

  OrderModel({this.id = 0, this.customer = 'Cliente balcão', required this.items, this.total = 0, this.status = 'Aguardando', this.prepMinutes = 15, this.createdAt = ''});

  factory OrderModel.fromJson(Map<String, dynamic> j) => OrderModel(
        id: asInt(j['id']),
        customer: asString(j['customer']),
        items: asString(j['items']),
        total: asDouble(j['total']),
        status: asString(j['status'], 'Aguardando'),
        prepMinutes: asInt(j['prep_minutes']),
        createdAt: asString(j['created_at']),
      );

  Map<String, dynamic> toJson() => {'customer': customer, 'items': items, 'total': total, 'status': status, 'prep_minutes': prepMinutes};
}
