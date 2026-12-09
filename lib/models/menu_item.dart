class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.available,
  });
  final int id;
  final String name;
  final String category;
  final double price;
  final String description;
  final bool available;
  factory MenuItem.fromMap(Map<String, Object?> row) => MenuItem(
        id: row['id'] as int,
        name: row['name'] as String,
        category: row['category'] as String,
        price: (row['price'] as num).toDouble(),
        description: row['description'] as String,
        available: (row['available'] as int) == 1,
      );
  Map<String, Object?> toMap() => {
        'name': name,
        'category': category,
        'price': price,
        'description': description,
        'available': available ? 1 : 0,
      };
}
