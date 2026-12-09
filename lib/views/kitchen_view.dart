import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/orders_controller.dart';
import '../models/order_model.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

/// Quadro de produção: Aguardando -> Em preparo -> Concluído.
class KitchenView extends StatefulWidget {
  const KitchenView({super.key});
  @override
  State<KitchenView> createState() => _KitchenViewState();
}

class _KitchenViewState extends State<KitchenView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<OrdersController>().load());
  }

  void _newOrder(BuildContext context) {
    final ctrl = context.read<OrdersController>();
    final key = GlobalKey<FormState>();
    final customer = TextEditingController();
    final items = TextEditingController();
    final total = TextEditingController();
    final prep = TextEditingController(text: '15');
    formDialog(
      context: context,
      title: 'Novo pedido',
      formKey: key,
      children: [
        appField(controller: customer, label: 'Cliente / mesa', validator: requiredField),
        gap(),
        appField(controller: items, label: 'Itens do pedido', maxLines: 3, validator: requiredField),
        gap(),
        appField(controller: total, label: 'Valor total (R\$)', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: (v) => (parseNumber(v ?? '') ?? -1) < 0 ? 'Informe um valor válido.' : null),
        gap(),
        appField(controller: prep, label: 'Tempo estimado (min)', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], validator: requiredField),
      ],
      onSave: () async {
        await ctrl.create(OrderModel(customer: customer.text.trim(), items: items.text.trim(), total: parseNumber(total.text) ?? 0, prepMinutes: int.tryParse(prep.text) ?? 15));
        if (context.mounted) showSnack(context, 'Informações salvas com sucesso!');
      },
    );
  }

  Widget _column(BuildContext context, String status, String title, List<OrderModel> list) {
    final ctrl = context.read<OrdersController>();
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: const Color(0xFFEEF1F6), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: Text('${list.length}', style: const TextStyle(fontSize: 11))),
        ]),
        const SizedBox(height: 12),
        if (list.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('Nenhum pedido nesta etapa.', style: TextStyle(color: AppColors.muted, fontSize: 12)))),
        for (final o in list)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Pedido #${o.id}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)), Text('${o.prepMinutes} min', style: const TextStyle(fontSize: 11))]),
              const SizedBox(height: 6),
              Text(o.customer, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              Text(o.items, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              const SizedBox(height: 4),
              Text('${dateTimeBr(o.createdAt)} · ${money(o.total)}', style: const TextStyle(fontSize: 10, color: AppColors.muted)),
              const SizedBox(height: 8),
              if (status == 'Concluído')
                const StatusPill('Pronto para entrega')
              else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: status == 'Aguardando' ? AppColors.orange : const Color(0xFFF3F5F8), foregroundColor: status == 'Aguardando' ? Colors.white : const Color(0xFF506075)),
                    onPressed: () async {
                      try {
                        await ctrl.setStatus(o.id, status == 'Aguardando' ? 'Em preparo' : 'Concluído');
                        if (context.mounted) showSnack(context, 'Pedido atualizado');
                      } catch (e) {
                        if (context.mounted) showSnack(context, '$e');
                      }
                    },
                    child: Text(status == 'Aguardando' ? '▶ Iniciar preparo' : '✓ Concluir pedido'),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<OrdersController>();
    List<OrderModel> by(String s) => c.items.where((o) => o.status == s).toList();
    return AsyncBody(
      loading: c.loading,
      hasData: c.items.isNotEmpty,
      error: c.error,
      onRetry: c.load,
      child: LayoutBuilder(builder: (context, box) {
        final cols = [('Aguardando', 'Aguardando'), ('Em preparo', 'Em preparo'), ('Concluído', 'Concluídos')];
        final wide = box.maxWidth >= 800;
        final widgets = [for (final x in cols) _column(context, x.$1, x.$2, by(x.$1))];
        return ListView(padding: const EdgeInsets.all(24), children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Expanded(child: Text('Atualize os pedidos conforme avançam na cozinha.', style: TextStyle(color: AppColors.muted, fontSize: 12))),
            FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: AppColors.orange), onPressed: () => _newOrder(context), icon: const Icon(Icons.add), label: const Text('Novo pedido')),
          ]),
          const SizedBox(height: 16),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (var i = 0; i < 3; i++) Expanded(child: Padding(padding: EdgeInsets.only(right: i < 2 ? 15 : 0), child: widgets[i]))])
          else
            for (final w in widgets) Padding(padding: const EdgeInsets.only(bottom: 15), child: w),
        ]);
      }),
    );
  }
}
