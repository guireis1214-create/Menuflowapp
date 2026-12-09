import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/finance_controller.dart';
import '../models/summary.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

class ReportsView extends StatefulWidget {
  const ReportsView({super.key});
  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<FinanceController>().load());
  }

  void _expense(BuildContext context) {
    final ctrl = context.read<FinanceController>();
    final key = GlobalKey<FormState>();
    final desc = TextEditingController();
    final amount = TextEditingController();
    formDialog(
      context: context,
      title: 'Registrar despesa',
      formKey: key,
      children: [
        appField(controller: desc, label: 'Descrição da despesa', validator: requiredField),
        gap(),
        appField(controller: amount, label: 'Valor (R\$)', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: (v) => (parseNumber(v ?? '') ?? -1) < 0 ? 'Informe um valor válido.' : null),
      ],
      onSave: () async {
        await ctrl.addExpense(desc.text.trim(), parseNumber(amount.text) ?? 0);
        if (context.mounted) showSnack(context, 'Informações salvas com sucesso!');
      },
    );
  }

  Widget _stat(String label, String value) => SizedBox(
        width: 220,
        child: AppCard(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          const SizedBox(height: 10),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        ])),
      );

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceController>();
    final r = f.report;
    final maxV = r.byMethod.fold<double>(1, (m, x) => x.total > m ? x.total : m);
    Widget bars(List<LabelTotal> l) => Column(children: [
          for (final x in l)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(x.label, style: const TextStyle(fontSize: 11)), Text(money(x.total), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))]),
                const SizedBox(height: 6),
                ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: (x.total / maxV).clamp(0.03, 1.0), minHeight: 8, color: AppColors.orange, backgroundColor: const Color(0xFFEDF0F5))),
              ]),
            ),
        ]);
    return AsyncBody(
      loading: f.loading,
      hasData: f.payments.isNotEmpty || r.sales > 0 || r.expenses > 0,
      error: f.error,
      onRetry: f.load,
      child: ListView(padding: const EdgeInsets.all(24), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Expanded(child: Text('Indicadores com base nos registros existentes', style: TextStyle(color: AppColors.muted, fontSize: 12))),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: AppColors.orange), onPressed: () => _expense(context), icon: const Icon(Icons.add), label: const Text('Registrar despesa')),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 14, runSpacing: 14, children: [
          _stat('Vendas recebidas', money(r.sales)),
          _stat('Despesas registradas', money(r.expenses)),
          _stat('Resultado estimado', money(r.result)),
          _stat('Pagamentos recebidos', '${r.paymentsCount}'),
          _stat('Ticket médio', money(r.averageTicket)),
        ]),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, c) {
          final a = AppCard(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Receita por forma de pagamento', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const Text('Distribuição dos valores recebidos', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            const SizedBox(height: 8),
            if (r.byMethod.isEmpty) const EmptyBox('Ainda não há pagamentos.') else bars(r.byMethod),
          ]));
          final b = AppCard(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Receita por categoria', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const Text('Soma dos preços cadastrados por categoria (referência de cardápio)', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            const SizedBox(height: 8),
            for (final x in r.byCategory) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(x.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), trailing: Text(money(x.total), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
          ]));
          return c.maxWidth >= 800
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 17), Expanded(child: b)])
              : Column(children: [a, const SizedBox(height: 14), b]);
        }),
      ]),
    );
  }
}
