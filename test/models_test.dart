import 'package:flutter_test/flutter_test.dart';
import 'package:menuflow/models/product.dart';
import 'package:menuflow/models/stock_item.dart';
import 'package:menuflow/models/summary.dart';

void main() {
  test('Product lê o JSON da API (available vem como 0/1)', () {
    final p = Product.fromJson({'id': 3, 'name': 'X-Burger', 'category': 'Lanches', 'price': 25, 'prep_minutes': 12, 'available': 1});
    expect(p.id, 3);
    expect(p.price, 25.0);
    expect(p.available, isTrue);
    expect(p.toJson()['prep_minutes'], 12);
  });

  test('StockItem.low compara quantidade com o mínimo', () {
    expect(StockItem(name: 'Pão', quantity: 2, minimum: 5).low, isTrue);
    expect(StockItem(name: 'Pão', quantity: 5, minimum: 5).low, isFalse);
  });

  test('ReportData lê listas por forma de pagamento', () {
    final r = ReportData.fromJson({'sales': 100, 'expenses': 40, 'result': 60, 'payments_count': 2, 'average_ticket': 50, 'by_method': [{'method': 'PIX', 'total': 100}], 'by_category': []});
    expect(r.result, 60.0);
    expect(r.byMethod.single.label, 'PIX');
  });
}
