import 'json_utils.dart';

class Employee {
  final int id;
  final String name, role, phone, shift, hireDate, status;

  Employee({this.id = 0, required this.name, this.role = 'Atendente', this.phone = '', this.shift = 'Integral', this.hireDate = '', this.status = 'Ativo'});

  bool get active => status == 'Ativo';

  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: asInt(j['id']),
        name: asString(j['name']),
        role: asString(j['role'], 'Atendente'),
        phone: asString(j['phone']),
        shift: asString(j['shift'], 'Integral'),
        hireDate: asString(j['hire_date']),
        status: asString(j['status'], 'Ativo'),
      );

  Map<String, dynamic> toJson() => {'name': name, 'role': role, 'phone': phone, 'shift': shift, 'hire_date': hireDate, 'status': status};
}
