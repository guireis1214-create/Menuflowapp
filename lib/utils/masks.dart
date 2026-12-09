import 'package:flutter/services.dart';
import 'validators.dart';

String applyPattern(String raw, String pattern) {
  final out = StringBuffer();
  var i = 0;
  for (final ch in pattern.split('')) {
    if (i >= raw.length) break;
    if (ch == '#') {
      out.write(raw[i++]);
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

String maskCpf(String v) => applyPattern(onlyDigits(v).length > 11 ? onlyDigits(v).substring(0, 11) : onlyDigits(v), '###.###.###-##');

String maskCnpj(String v) {
  var s = v.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase();
  if (s.length > 14) s = s.substring(0, 14);
  return applyPattern(s, '##.###.###/####-##');
}

String maskCep(String v) {
  var d = onlyDigits(v);
  if (d.length > 8) d = d.substring(0, 8);
  return applyPattern(d, '#####-###');
}

String maskPhone(String v) {
  var d = onlyDigits(v);
  if (d.length > 11) d = d.substring(0, 11);
  return applyPattern(d, d.length > 10 ? '(##) #####-####' : '(##) ####-####');
}

/// Formatter genérico: recebe uma das funções acima e aplica enquanto a pessoa digita.
class MaskFormatter extends TextInputFormatter {
  final String Function(String) mask;
  MaskFormatter(this.mask);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = mask(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
