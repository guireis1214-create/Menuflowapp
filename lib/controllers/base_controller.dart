import 'package:flutter/foundation.dart';

/// Evita erro de "notifyListeners depois de dispose" quando a tela fecha no meio de uma requisição.
mixin SafeNotifier on ChangeNotifier {
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }
}
