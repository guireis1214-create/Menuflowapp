import 'json_utils.dart';

class Payment {
  final int id;
  final int? orderId;
  final String customer, method, status, createdAt;
  final double amount;

  Payment({this.id = 0, this.orderId, this.customer = 'Cliente balcão', this.amount = 0, this.method = 'PIX', this.status = 'Pago', this.createdAt = ''});

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
        id: asInt(j['id']),
        orderId: j['order_id'] == null ? null : asInt(j['order_id']),
        customer: asString(j['customer']),
        amount: asDouble(j['amount']),
        method: asString(j['method'], 'PIX'),
        status: asString(j['status'], 'Pago'),
        createdAt: asString(j['created_at']),
      );

  Map<String, dynamic> toJson() => {'order_id': orderId, 'customer': customer, 'amount': amount, 'method': method, 'status': status};
}
