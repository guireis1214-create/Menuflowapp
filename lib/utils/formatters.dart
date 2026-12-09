/// Formata valores para exibição: R$ 1.234,56
String money(num v) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  final inteiro = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < inteiro.length; i++) {
    if (i > 0 && (inteiro.length - i) % 3 == 0) buf.write('.');
    buf.write(inteiro[i]);
  }
  return '${neg ? '-' : ''}R\$ $buf,${parts[1]}';
}

/// "2026-12-08T10:30:00" -> "08/12/2026 10:30" (o servidor manda em UTC; mostramos no horário do aparelho)
String dateTimeBr(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  var d = DateTime.tryParse(iso);
  if (d == null) return iso;
  if (!d.isUtc) d = DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
  d = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// Número sem ".0" quando for inteiro (ex.: 5.0 -> "5", 2.5 -> "2.5").
String qty(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
