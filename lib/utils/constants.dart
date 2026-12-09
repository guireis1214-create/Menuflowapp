import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Configuração geral do app.
class AppConfig {
  /// Dá para trocar na hora de rodar:  flutter run --dart-define=API_URL=https://meu-app.onrender.com
  static const String _apiFromEnv = String.fromEnvironment('API_URL');

  static const String _renderUrl = 'https://menuflow-b30n.onrender.com';

  static String get apiUrl {
    if (_apiFromEnv.isNotEmpty) return _apiFromEnv.replaceAll(RegExp(r'/+$'), '');
    if (kIsWeb) {
      final b = Uri.base;
      final isLocal = b.host == 'localhost' || b.host == '127.0.0.1';
      // Rodando "flutter run -d chrome": a API fica na porta 8000.
      // Publicado junto com o backend (mesmo endereço): usa a própria origem.
      return (isLocal && b.port != 8000) ? 'http://localhost:8000' : b.origin;
    }
    // APK / celular real: usa o backend publicado no Render.
    // (Para testar no emulador com a API local: --dart-define=API_URL=http://10.0.2.2:8000)
    return _renderUrl;
  }
}

class AppColors {
  static const navy = Color(0xFF15243B);
  static const navy2 = Color(0xFF203552);
  static const orange = Color(0xFFF28B32);
  static const bg = Color(0xFFF5F7FB);
  static const text = Color(0xFF1D2939);
  static const muted = Color(0xFF7A8798);
  static const line = Color(0xFFE7EBF1);
  static const green = Color(0xFF169B62);
  static const red = Color(0xFFD94A4A);
}

const List<String> kUfs = [
  'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MT', 'MS', 'MG', 'PA',
  'PB', 'PR', 'PE', 'PI', 'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', 'SP', 'SE', 'TO',
];
