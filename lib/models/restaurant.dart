import 'json_utils.dart';

/// Dados do próprio restaurante logado (GET /api/restaurant) - usado no mapa.
class RestaurantInfo {
  final String name, address, cep, street, number, district, city, state, phone;
  RestaurantInfo({this.name = '', this.address = '', this.cep = '', this.street = '', this.number = '', this.district = '', this.city = '', this.state = '', this.phone = ''});

  factory RestaurantInfo.fromJson(Map<String, dynamic> j) => RestaurantInfo(
        name: asString(j['name']),
        address: asString(j['address']),
        cep: asString(j['cep']),
        street: asString(j['street']),
        number: asString(j['number']),
        district: asString(j['district']),
        city: asString(j['city']),
        state: asString(j['state']),
        phone: asString(j['phone']),
      );
}

/// Linha da lista do administrador geral (GET /api/platform/restaurants).
class PlatformRestaurant {
  final int id;
  final String name, owner, email, phone, address, status, createdAt, cnpj, cpfMasked, city, state, reviewNote;
  final String cep, street, number, district; // usados para localizar o restaurante no mapa
  final String? reviewedAt;

  PlatformRestaurant({
    required this.id,
    required this.name,
    this.owner = '',
    this.email = '',
    this.phone = '',
    this.address = '',
    required this.status,
    this.createdAt = '',
    this.cnpj = '',
    this.cpfMasked = '',
    this.city = '',
    this.state = '',
    this.reviewNote = '',
    this.cep = '',
    this.street = '',
    this.number = '',
    this.district = '',
    this.reviewedAt,
  });

  factory PlatformRestaurant.fromJson(Map<String, dynamic> j) => PlatformRestaurant(
        id: asInt(j['id']),
        name: asString(j['name']),
        owner: asString(j['owner']),
        email: asString(j['email']),
        phone: asString(j['phone']),
        address: asString(j['address']),
        status: asString(j['status']),
        createdAt: asString(j['created_at']),
        cnpj: asString(j['cnpj']),
        cpfMasked: asString(j['cpf_masked']),
        city: asString(j['city']),
        state: asString(j['state']),
        reviewNote: asString(j['review_note']),
        cep: asString(j['cep']),
        street: asString(j['street']),
        number: asString(j['number']),
        district: asString(j['district']),
        reviewedAt: j['reviewed_at'] == null ? null : '${j['reviewed_at']}',
      );
}
