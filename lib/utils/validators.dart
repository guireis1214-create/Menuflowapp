/// Validações de documentos brasileiros (iguais às do backend Python).

String onlyDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

bool emailOk(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());

bool cpfOk(String value) {
  final d = onlyDigits(value);
  if (d.length != 11 || RegExp(r'^(\d)\1+$').hasMatch(d)) return false;
  for (final n in [9, 10]) {
    var total = 0;
    for (var i = 0; i < n; i++) {
      total += int.parse(d[i]) * (n + 1 - i);
    }
    if ((total * 10) % 11 % 10 != int.parse(d[n])) return false;
  }
  return true;
}

/// Aceita CNPJ numérico e o alfanumérico (valor = código ASCII - 48, módulo 11).
bool cnpjOk(String value) {
  final c = value.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase();
  if (!RegExp(r'^[0-9A-Z]{12}[0-9]{2}$').hasMatch(c) || RegExp(r'^(.)\1+$').hasMatch(c)) {
    return false;
  }
  const w1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  const w2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  int dv(String s, List<int> w) {
    var t = 0;
    for (var i = 0; i < w.length; i++) {
      t += (s.codeUnitAt(i) - 48) * w[i];
    }
    final r = t % 11;
    return r < 2 ? 0 : 11 - r;
  }

  final d1 = dv(c.substring(0, 12), w1);
  final d2 = dv('${c.substring(0, 12)}$d1', w2);
  return c.substring(12) == '$d1$d2';
}

bool cepOk(String value) {
  final d = onlyDigits(value);
  return d.length == 8 && d != '00000000';
}

/// Converte "12,50" ou "12.50" em número. Devolve null se não der.
double? parseNumber(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
