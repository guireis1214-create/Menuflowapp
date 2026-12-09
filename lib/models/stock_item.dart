import 'json_utils.dart';

class StockItem {
  final int id;
  final String name, category, expiry;
  final double quantity, minimum;

  StockItem({this.id = 0, required this.name, this.category = 'Geral', this.quantity = 0, this.minimum = 0, this.expiry = ''});

  bool get low => quantity < minimum;

  factory StockItem.fromJson(Map<String, dynamic> j) => StockItem(
        id: asInt(j['id']),
        name: asString(j['name']),
        category: asString(j['category'], 'Geral'),
        quantity: asDouble(j['quantity']),
        minimum: asDouble(j['minimum']),
        expiry: asString(j['expiry']),
      );

  Map<String, dynamic> toJson() => {'name': name, 'category': category, 'quantity': quantity, 'minimum': minimum, 'expiry': expiry};
}
