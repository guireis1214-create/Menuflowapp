import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/stock_controller.dart';
import '../models/stock_item.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

class StockView extends StatefulWidget {
  const StockView({super.key});
  @override
  State<StockView> createState() => _StockViewState();
}

class _StockViewState extends State<StockView> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<StockController>().load());
  }

  void _form(BuildContext context, {StockItem? s}) {
    final ctrl = context.read<StockController>();
    final key = GlobalKey<FormState>();
    final name = TextEditingController(text: s?.name ?? '');
    final cat = TextEditingController(text: s?.category ?? 'Geral');
    final q = TextEditingController(text: s == null ? '' : qty(s.quantity));
    final min = TextEditingController(text: s == null ? '' : qty(s.minimum));
    String? num(String? v) => (parseNumber(v ?? '') ?? -1) < 0 ? 'Informe um número válido.' : null;
    formDialog(
      context: context,
      title: s == null ? 'Item de estoque' : 'Editar item de estoque',
      formKey: key,
      children: [
        appField(controller: name, label: 'Nome do item', validator: requiredField),
        gap(),
        appField(controller: cat, label: 'Categoria'),
        gap(),
        appField(controller: q, label: 'Quantidade atual', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: num),
        gap(),
        appField(controller: min, label: 'Quantidade mínima', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: num),
      ],
      onSave: () async {
        await ctrl.save(StockItem(name: name.text.trim(), category: cat.text.trim().isEmpty ? 'Geral' : cat.text.trim(), quantity: parseNumber(q.text) ?? 0, minimum: parseNumber(min.text) ?? 0, expiry: s?.expiry ?? ''), id: s?.id);
        if (context.mounted) showSnack(context, 'Informações salvas com sucesso!');
      },
    );
  }

  void _movement(BuildContext context, List<StockItem> items) {
    if (items.isEmpty) {
      showSnack(context, 'Cadastre um item primeiro');
      return;
    }
    final ctrl = context.read<StockController>();
    final key = GlobalKey<FormState>();
    var item = items.first.id;
    var kind = 'Entrada';
    final quantity = TextEditingController();
    final note = TextEditingController();
    formDialog(
      context: context,
      title: 'Movimentar estoque',
      formKey: key,
      children: [
        DropdownButtonFormField<int>(
          initialValue: item,
          items: [for (final i in items) DropdownMenuItem(value: i.id, child: Text(i.name))],
          onChanged: (v) => item = v ?? item,
          decoration: inputDeco('Item'),
        ),
        gap(),
        appDropdown(label: 'Movimento', initial: kind, options: const ['Entrada', 'Saída'], onChanged: (v) => kind = v),
        gap(),
        appField(controller: quantity, label: 'Quantidade', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: (v) => (parseNumber(v ?? '') ?? 0) <= 0 ? 'Informe uma quantidade maior que zero.' : null),
        gap(),
        appField(controller: note, label: 'Observação (opcional)'),
      ],
      onSave: () async {
        await ctrl.move(item, kind, parseNumber(quantity.text)!, note.text.trim());
        if (context.mounted) showSnack(context, 'Movimentação registrada');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<StockController>();
    final list = c.items.where((s) => '${s.name} ${s.category}'.toLowerCase().contains(_q.toLowerCase())).toList();
    return AsyncBody(
      loading: c.loading,
      hasData: c.items.isNotEmpty,
      error: c.error,
      onRetry: c.load,
      child: ListView(padding: const EdgeInsets.all(24), children: [
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(width: 260, child: TextField(decoration: inputDeco('Buscar ingrediente…').copyWith(prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _q = v))),
          OutlinedButton.icon(onPressed: () => _movement(context, c.items), icon: const Icon(Icons.swap_horiz), label: const Text('Movimentar estoque')),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: AppColors.orange), onPressed: () => _form(context), icon: const Icon(Icons.add), label: const Text('Novo item')),
        ]),
        const SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Inventário', style: TextStyle(fontWeight: FontWeight.w700)), Text('${c.items.where((x) => x.low).length} itens com estoque baixo', style: const TextStyle(color: AppColors.muted, fontSize: 12))])),
            const Divider(height: 1),
            if (list.isEmpty) const EmptyBox('Nenhum item de estoque.'),
            for (final s in list) ...[
              ListTile(
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('${s.category} · ${qty(s.quantity)} (mín. ${qty(s.minimum)})', style: const TextStyle(fontSize: 11)),
                    StatusPill(s.low ? 'Estoque baixo' : 'Normal', kind: s.low ? PillKind.off : PillKind.ok),
                  ]),
                ),
                trailing: IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined), onPressed: () => _form(context, s: s)),
              ),
              const Divider(height: 1),
            ],
          ]),
        ),
      ]),
    );
  }
}
