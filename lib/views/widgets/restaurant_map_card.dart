import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/restaurant.dart';
import '../../services/geocoding_service.dart';
import '../../utils/constants.dart';

enum _MapSize { minimized, normal, large }

/// Cartão com o Google Maps mostrando a localização do restaurante.
/// Botões no topo: minimizar/restaurar e aumentar/diminuir o mapa.
class RestaurantMapCard extends StatefulWidget {
  final PlatformRestaurant restaurant;
  final String subtitle;
  const RestaurantMapCard({super.key, required this.restaurant, this.subtitle = 'Veja onde fica o estabelecimento'});

  @override
  State<RestaurantMapCard> createState() => _RestaurantMapCardState();
}

class _RestaurantMapCardState extends State<RestaurantMapCard> {
  GoogleMapController? _map;
  _MapSize _size = _MapSize.normal;
  GeoResult? _geo;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  Future<void> _locate({bool force = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final g = await GeocodingService.locate(widget.restaurant, force: force);
      if (!mounted) return;
      setState(() {
        _geo = g;
        _loading = false;
        if (g == null) _error = 'Não encontramos este endereço no mapa. Confira o endereço informado no cadastro.';
      });
    } on GeocodingException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  double get _zoom => switch (_geo?.precision) { GeoPrecision.exact => 17.0, GeoPrecision.street => 16.0, _ => 12.5 };

  LatLng get _point => LatLng(_geo!.lat, _geo!.lng);

  void _setSize(_MapSize s) {
    setState(() {
      if (s == _MapSize.minimized) _map = null; // o mapa sai da tela; um novo controlador nasce ao restaurar
      _size = s;
    });
  }

  double _height(BuildContext context) {
    final screen = MediaQuery.of(context).size.height;
    return _size == _MapSize.large ? math.min(420.0, screen * 0.5) : 220.0;
  }

  @override
  Widget build(BuildContext context) {
    final minimized = _size == _MapSize.minimized;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: const [BoxShadow(color: Color(0x1A15243B), blurRadius: 14, offset: Offset(0, 5))],
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeInOutCubic,
        alignment: Alignment.topCenter,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _header(minimized),
          if (!minimized) SizedBox(height: _height(context), child: _body()),
        ]),
      ),
    );
  }

  Widget _header(bool minimized) {
    Widget btn(IconData icon, String tip, VoidCallback onTap) => Tooltip(
          message: tip,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 19, color: Colors.white),
            ),
          ),
        );
    final large = _size == _MapSize.large;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.navy, AppColors.navy2])),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.location_on, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Localização no mapa', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            Text(widget.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11)),
          ]),
        ),
        btn(minimized ? Icons.expand_more : Icons.remove, minimized ? 'Restaurar mapa' : 'Minimizar mapa', () => _setSize(minimized ? _MapSize.normal : _MapSize.minimized)),
        const SizedBox(width: 6),
        btn(large ? Icons.close_fullscreen : Icons.open_in_full, large ? 'Diminuir mapa' : 'Aumentar mapa', () => _setSize(large ? _MapSize.normal : _MapSize.large)),
      ]),
    );
  }

  Widget _body() {
    if (_loading) {
      return Container(
        color: const Color(0xFFEFF3F9),
        child: const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.orange)),
            SizedBox(height: 12),
            Text('Localizando endereço…', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      );
    }
    final g = _geo;
    if (g == null) {
      return Container(
        color: const Color(0xFFEFF3F9),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.location_off_outlined, size: 34, color: AppColors.muted),
            const SizedBox(height: 8),
            Text(_error ?? 'Localização indisponível.', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(widget.restaurant.address, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: AppColors.text)),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: () => _locate(force: true), icon: const Icon(Icons.refresh, size: 16), label: const Text('Tentar de novo')),
          ]),
        ),
      );
    }

    final approx = g.precision != GeoPrecision.exact;
    final point = _point;
    return Stack(children: [
      GoogleMap(
        initialCameraPosition: CameraPosition(target: point, zoom: _zoom),
        onMapCreated: (c) => _map = c,
        markers: {
          Marker(
            markerId: const MarkerId('restaurante'),
            position: point,
            infoWindow: InfoWindow(title: widget.restaurant.name, snippet: widget.restaurant.address),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          ),
        },
        circles: approx
            ? {
                Circle(
                  circleId: const CircleId('area'),
                  center: point,
                  radius: g.precision == GeoPrecision.city ? 1500 : 120,
                  fillColor: AppColors.orange.withValues(alpha: 0.14),
                  strokeColor: AppColors.orange,
                  strokeWidth: 2,
                ),
              }
            : const {},
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        myLocationButtonEnabled: false,
        rotateGesturesEnabled: false,
        tiltGesturesEnabled: false,
        compassEnabled: false,
        // deixa o mapa arrastar mesmo dentro do diálogo que rola
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
      ),
      // endereço
      Positioned(
        left: 10,
        right: 62,
        top: 10,
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Color(0x2215243B), blurRadius: 8, offset: Offset(0, 2))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(widget.restaurant.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 2),
              Text(widget.restaurant.address.isEmpty ? '—' : widget.restaurant.address, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              if (approx) ...[
                const SizedBox(height: 4),
                Text(g.precision == GeoPrecision.city ? 'Posição aproximada (só a cidade foi localizada)' : 'Posição aproximada (rua/CEP)', style: const TextStyle(fontSize: 10.5, color: Color(0xFFB77A16), fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
        ),
      ),
      // zoom + recentralizar
      Positioned(
        right: 10,
        top: 10,
        child: Column(children: [
          _mapBtn(Icons.add, 'Aproximar', () => _map?.animateCamera(CameraUpdate.zoomIn())),
          const SizedBox(height: 6),
          _mapBtn(Icons.remove, 'Afastar', () => _map?.animateCamera(CameraUpdate.zoomOut())),
          const SizedBox(height: 6),
          _mapBtn(Icons.my_location, 'Centralizar no restaurante', () => _map?.animateCamera(CameraUpdate.newLatLngZoom(point, _zoom))),
        ]),
      ),
    ]);
  }

  Widget _mapBtn(IconData icon, String tip, VoidCallback onTap) => Tooltip(
        message: tip,
        child: Material(
          color: Colors.white,
          elevation: 3,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(borderRadius: BorderRadius.circular(10), onTap: onTap, child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 20, color: AppColors.navy))),
        ),
      );
}
