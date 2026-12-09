import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/employees_controller.dart';
import '../models/employee.dart';
import '../utils/constants.dart';
import '../utils/masks.dart';
import 'widgets/common.dart';

class EmployeesView extends StatefulWidget {
  const EmployeesView({super.key});
  @override
  State<EmployeesView> createState() => _EmployeesViewState();
}

class _EmployeesViewState extends State<EmployeesView> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<EmployeesController>().load());
  }

  void _form(BuildContext context, {Employee? e}) {
    final ctrl = context.read<EmployeesController>();
    final key = GlobalKey<FormState>();
    final name = TextEditingController(text: e?.name ?? '');
    final phone = TextEditingController(text: e?.phone ?? '');
    final hire = TextEditingController(text: e?.hireDate ?? '');
    var role = e?.role ?? 'Atendente', shift = e?.shift ?? 'Integral', status = e?.status ?? 'Ativo';
    formDialog(
      context: context,
      title: e == null ? 'Cadastro de funcionário' : 'Editar funcionário',
      formKey: key,
      children: [
        appField(controller: name, label: 'Nome completo', validator: requiredField),
        gap(),
        appDropdown(label: 'Cargo', initial: role, options: const ['Cozinheiro', 'Atendente', 'Garçom', 'Gerente', 'Caixa', 'Auxiliar de cozinha'], onChanged: (v) => role = v),
        gap(),
        appField(controller: phone, label: 'Telefone / contato', keyboard: TextInputType.phone, formatters: [FilteringTextInputFormatter.digitsOnly, MaskFormatter(maskPhone)]),
        gap(),
        appDropdown(label: 'Turno', initial: shift, options: const ['Manhã', 'Tarde', 'Noite', 'Integral'], onChanged: (v) => shift = v),
        gap(),
        TextFormField(
          controller: hire,
          readOnly: true,
          decoration: inputDeco('Data de admissão').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18)),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
            if (d != null) hire.text = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          },
        ),
        gap(),
        appDropdown(label: 'Status', initial: status, options: const ['Ativo', 'Inativo'], onChanged: (v) => status = v),
      ],
      onSave: () async {
        await ctrl.save(Employee(name: name.text.trim(), role: role, phone: phone.text, shift: shift, hireDate: hire.text, status: status), id: e?.id);
        if (context.mounted) showSnack(context, 'Informações salvas com sucesso!');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<EmployeesController>();
    final list = c.items.where((e) => '${e.name} ${e.role}'.toLowerCase().contains(_q.toLowerCase())).toList();
    return AsyncBody(
      loading: c.loading,
      hasData: c.items.isNotEmpty,
      error: c.error,
      onRetry: c.load,
      child: ListView(padding: const EdgeInsets.all(24), children: [
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(width: 260, child: TextField(decoration: inputDeco('Buscar colaborador…').copyWith(prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _q = v))),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: AppColors.orange), onPressed: () => _form(context), icon: const Icon(Icons.add), label: const Text('Adicionar funcionário')),
        ]),
        const SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Equipe cadastrada', style: TextStyle(fontWeight: FontWeight.w700)), Text('${c.items.length} colaboradores', style: const TextStyle(color: AppColors.muted, fontSize: 12))])),
            const Divider(height: 1),
            if (list.isEmpty) const EmptyBox('Nenhum colaborador cadastrado.'),
            for (final e in list) ...[
              ListTile(
                title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('${e.role} · ${e.shift} · ${e.phone.isEmpty ? '—' : e.phone}', style: const TextStyle(fontSize: 11)),
                    StatusPill(e.status, kind: e.active ? PillKind.ok : PillKind.off),
                  ]),
                ),
                trailing: IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined), onPressed: () => _form(context, e: e)),
              ),
              const Divider(height: 1),
            ],
          ]),
        ),
      ]),
    );
  }
}
