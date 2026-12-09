import 'json_utils.dart';

class Product {
  final int id;
  final String name, category, description, ingredients;
  final double price;
  final int prepMinutes;
  final bool available;

  Product({
    this.id = 0,
    required this.name,
    this.category = 'Geral',
    this.price = 0,
    this.description = '',
    this.ingredients = '',
    this.prepMinutes = 0,
    this.available = true,
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: asInt(j['id']),
        name: asString(j['name']),
        category: asString(j['category'], 'Geral'),
        price: asDouble(j['price']),
        description: asString(j['description']),
        ingredients: asString(j['ingredients']),
        prepMinutes: asInt(j['prep_minutes']),
        available: asBool(j['available']),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'category': category,
        'price': price,
        'description': description,
        'ingredients': ingredients,
        'prep_minutes': prepMinutes,
        'available': available,
      };
}
