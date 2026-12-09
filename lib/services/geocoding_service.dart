import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/restaurant.dart';

/// Quão certeira é a posição encontrada.
enum GeoPrecision { exact, street, city }

class GeoResult {
  final double lat, lng;
  final GeoPrecision precision;
  const GeoResult(this.lat, this.lng, this.precision);
}

class GeocodingException implements Exception {
  final String message;
  GeocodingException(this.message);
  @override
  String toString() => message;
}

/// Transforma o endereço do cadastro em latitude/longitude usando o Nominatim
/// (geocodificador gratuito do OpenStreetMap, sem chave de API).
/// Tenta do mais preciso (rua + número) para o menos preciso (cidade).
class GeocodingService {
  static final Map<int, GeoResult> _cache = {};

  static Future<GeoResult?> locate(PlatformRestaurant r, {bool force = false}) async {
    if (!force && _cache.containsKey(r.id)) return _cache[r.id];

    String join(List<String> p) => p.where((x) => x.trim().isNotEmpty).map((x) => x.trim()).join(', ');
    final attempts = <_Attempt>[];

    if (r.street.trim().isNotEmpty) {
      attempts.add(_Attempt({'q': join(['${r.street} ${r.number}'.trim(), r.district, r.city, r.state, 'Brasil'])}, r.number.trim().isEmpty ? GeoPrecision.street : GeoPrecision.exact));
      attempts.add(_Attempt({'q': join([r.street, r.city, r.state, 'Brasil'])}, GeoPrecision.street));
    } else if (r.address.trim().isNotEmpty) {
      attempts.add(_Attempt({'q': '${r.address}, Brasil'}, GeoPrecision.street));
    }
    if (r.cep.replaceAll(RegExp(r'\D'), '').length == 8) {
      attempts.add(_Attempt({'postalcode': r.cep, 'country': 'Brazil'}, GeoPrecision.street));
    }
    if (r.city.trim().isNotEmpty) {
      attempts.add(_Attempt({'city': r.city.trim(), if (r.state.trim().isNotEmpty) 'state': r.state.trim(), 'country': 'Brazil'}, GeoPrecision.city));
    }

    var anyAnswer = false;
    for (var i = 0; i < attempts.length; i++) {
      if (i > 0) await Future.delayed(const Duration(milliseconds: 1100)); // Nominatim: no máx. 1 consulta/segundo
      final a = attempts[i];
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {...a.params, 'format': 'jsonv2', 'limit': '1', 'accept-language': 'pt-BR'});
        final res = await http.get(uri, headers: kIsWeb ? const {} : const {'User-Agent': 'MenuFlow/1.0 (projeto academico)'}).timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;
        anyAnswer = true;
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data is List && data.isNotEmpty) {
          final lat = double.tryParse('${data.first['lat']}');
          final lon = double.tryParse('${data.first['lon']}');
          if (lat != null && lon != null) {
            final found = GeoResult(lat, lon, a.precision);
            _cache[r.id] = found;
            return found;
          }
        }
      } catch (_) {
        // tenta o próximo
      }
    }
    if (!anyAnswer) throw GeocodingException('Não foi possível consultar o mapa. Confira a internet e tente de novo.');
    return null;
  }
}

class _Attempt {
  final Map<String, String> params;
  final GeoPrecision precision;
  _Attempt(this.params, this.precision);
}
