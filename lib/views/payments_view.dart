import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/finance_controller.dart';
import '../models/payment.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

class PaymentsView extends StatefulWidget {
  const PaymentsView({super.key});
  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  String _q = '', _method = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<FinanceController>().load());
  }

  void _form(BuildContext context) {
    final ctrl = context.read<FinanceController>();
    final key = GlobalKey<FormState>();
    final order = TextEditingController();
    final customer = TextEditingController();
    final amount = TextEditingController();
    var method = 'PIX', status = 'Pago';
    formDialog(
      context: context,
      title: 'Registrar pagamento',
      formKey: key,
      children: [
        appField(controller: order, label: 'Número do pedido (opcional)', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
        gap(),
        appField(controller: customer, label: 'Cliente / mesa', validator: requiredField),
        gap(),
        appField(controller: amount, label: 'Valor recebido (R\$)', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: (v) => (parseNumber(v ?? '') ?? -1) < 0 ? 'Informe um valor válido.' : null),
        gap(),
        appDropdown(label: 'Forma de pagamento', initial: method, options: const ['PIX', 'Cartão', 'Dinheiro'], onChanged: (v) => method = v),
        gap(),
        appDropdown(label: 'Status', initial: status, options: const ['Pago', 'Pendente'], onChanged: (v) => status = v),
      ],
      onSave: () async {
        await ctrl.addPayment(Payment(orderId: int.tryParse(order.text), customer: customer.text.trim(), amount: parseNumber(amount.text) ?? 0, method: method, status: status));
        if (context.mounted) showSnack(context, 'Informações salvas com sucesso!');
      },
    );
  }

  Widget _stat(String label, String value, String note) => SizedBox(
        width: 210,
        child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF7C8999))),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(note, style: const TextStyle(fontSize: 10, color: Color(0xFF8A97A8))),
        ])),
      );

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceController>();
    final r = f.report;
    final list = f.payments.where((p) => (_method.isEmpty || p.method == _method) && p.customer.toLowerCase().contains(_q.toLowerCase())).toList();
    return AsyncBody(
      loading: f.loading,
      hasData: f.payments.isNotEmpty || r.sales > 0,
      error: f.error,
      onRetry: f.load,
      child: ListView(padding: const EdgeInsets.all(24), children: [
        Wrap(spacing: 14, runSpacing: 14, children: [
          _stat('Total recebido', money(r.sales), 'Pagamentos com status Pago'),
          _stat('Transações pagas', '${r.paymentsCount}', 'Registros confirmados'),
          _stat('Ticket médio', money(r.averageTicket), 'Média por transação'),
          _stat('Formas de pagamento', '${f.payments.map((p) => p.method).toSet().length}', 'Métodos registrados'),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(width: 240, child: TextField(decoration: inputDeco('Buscar cliente…').copyWith(prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _q = v))),
          SizedBox(
            width: 200,
            child: DropdownButtonFormField<String>(
              initialValue: _method,
              items: const [DropdownMenuItem(value: '', child: Text('Todas as formas')), DropdownMenuItem(value: 'PIX', child: Text('PIX')), DropdownMenuItem(value: 'Cartão', child: Text('Cartão')), DropdownMenuItem(value: 'Dinheiro', child: Text('Dinheiro'))],
              onChanged: (v) => setState(() => _method = v ?? ''),
              decoration: inputDeco('Forma'),
            ),
          ),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: AppColors.orange), onPressed: () => _form(context), icon: const Icon(Icons.add), label: const Text('Registrar pagamento')),
        ]),
        const SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Transações', style: TextStyle(fontWeight: FontWeight.w700)),
                OutlinedButton(onPressed: () => showSnack(context, 'Caixa fechado com base nos pagamentos registrados.'), child: const Text('Fechar caixa')),
              ]),
            ),
            const Divider(height: 1),
            if (list.isEmpty) const EmptyBox('Nenhuma transação registrada.'),
            for (final p in list) ...[
              ListTile(
                title: Text(p.customer, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: Text('${p.orderId == null ? 'Sem pedido' : 'Pedido #${p.orderId}'} · ${p.method} · ${dateTimeBr(p.createdAt)}', style: const TextStyle(fontSize: 11)),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  StatusPill(p.status, kind: p.status == 'Pago' ? PillKind.ok : PillKind.warn),
                ]),
              ),
              const Divider(height: 1),
            ],
          ]),
        ),
      ]),
    );
  }
}
