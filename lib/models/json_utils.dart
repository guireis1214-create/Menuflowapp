/// Funções pequenas para ler o JSON da API sem quebrar quando vem null ou tipo diferente.
double asDouble(dynamic v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
int asInt(dynamic v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);
String asString(dynamic v, [String fallback = '']) => v == null ? fallback : '$v';
bool asBool(dynamic v) => v == true || v == 1 || v == '1';
