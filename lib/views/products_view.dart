import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/products_controller.dart';
import '../models/product.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

const kProductCategories = ['Lanches', 'Pratos principais', 'Acompanhamentos', 'Bebidas', 'Sobremesas', 'Geral'];

class ProductsView extends StatefulWidget {
  const ProductsView({super.key});
  @override
  State<ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<ProductsView> {
  String _q = '', _cat = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<ProductsController>().load());
  }

  void _form(BuildContext context, {Product? p}) {
    final ctrl = context.read<ProductsController>();
    final key = GlobalKey<FormState>();
    final name = TextEditingController(text: p?.name ?? '');
    final price = TextEditingController(text: p == null ? '' : p.price.toStringAsFixed(2));
    final desc = TextEditingController(text: p?.description ?? '');
    final ingr = TextEditingController(text: p?.ingredients ?? '');
    final prep = TextEditingController(text: '${p?.prepMinutes ?? 15}');
    var cat = p?.category ?? 'Lanches';
    var available = p?.available ?? true;
    formDialog(
      context: context,
      title: p == null ? 'Cadastro de produto' : 'Editar produto',
      formKey: key,
      children: [
        appField(controller: name, label: 'Nome do produto', validator: requiredField),
        gap(),
        appDropdown(label: 'Categoria', initial: cat, options: kProductCategories, onChanged: (v) => cat = v),
        gap(),
        appField(controller: price, label: 'Preço (R\$)', keyboard: const TextInputType.numberWithOptions(decimal: true), validator: (v) => (parseNumber(v ?? '') ?? -1) < 0 ? 'Informe um valor válido.' : null),
        gap(),
        appField(controller: desc, label: 'Descrição', maxLines: 2),
        gap(),
        appField(controller: ingr, label: 'Ingredientes', maxLines: 2),
        gap(),
        appField(controller: prep, label: 'Tempo de preparo (min)', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
        StatefulBuilder(builder: (ctx, set) => SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Disponível no cardápio'), value: available, onChanged: (v) => set(() => available = v))),
      ],
      onSave: () async {
        await ctrl.save(
          Product(name: name.text.trim(), category: cat, price: parseNumber(price.text) ?? 0, description: desc.text.trim(), ingredients: ingr.text.trim(), prepMinutes: int.tryParse(prep.text) ?? 0, available: available),
          id: p?.id,
        );
        if (context.mounted) showSnack(context, 'Informações salvas com sucesso!');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ProductsController>();
    final cats = {...c.items.map((e) => e.category)}.toList();
    final list = c.items.where((p) => (_cat.isEmpty || p.category == _cat) && '${p.name} ${p.category}'.toLowerCase().contains(_q.toLowerCase())).toList();
    return AsyncBody(
      loading: c.loading,
      hasData: c.items.isNotEmpty,
      error: c.error,
      onRetry: c.load,
      child: ListView(padding: const EdgeInsets.all(24), children: [
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(width: 260, child: TextField(decoration: inputDeco('Buscar produto…').copyWith(prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _q = v))),
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String>(
              initialValue: cats.contains(_cat) ? _cat : '',
              items: [const DropdownMenuItem(value: '', child: Text('Todas as categorias')), for (final x in cats) DropdownMenuItem(value: x, child: Text(x))],
              onChanged: (v) => setState(() => _cat = v ?? ''),
              decoration: inputDeco('Categoria'),
            ),
          ),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: AppColors.orange), onPressed: () => _form(context), icon: const Icon(Icons.add), label: const Text('Novo produto')),
        ]),
        const SizedBox(height: 16),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Produtos do cardápio', style: TextStyle(fontWeight: FontWeight.w700)), Text('${c.items.length} produtos cadastrados', style: const TextStyle(color: AppColors.muted, fontSize: 12))])),
            const Divider(height: 1),
            if (list.isEmpty) const EmptyBox('Cadastre o primeiro produto para começar.'),
            for (final p in list) ...[
              ListTile(
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('${p.category} · ${money(p.price)} · ${p.prepMinutes} min', style: const TextStyle(fontSize: 11)),
                    StatusPill(p.available ? 'Disponível' : 'Indisponível', kind: p.available ? PillKind.ok : PillKind.off),
                  ]),
                ),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined), onPressed: () => _form(context, p: p)),
                  IconButton(
                    tooltip: 'Excluir',
                    icon: const Icon(Icons.delete_outline, color: AppColors.red),
                    onPressed: () async {
                      final ctrl = context.read<ProductsController>();
                      if (!await confirmDialog(context, 'Excluir produto', 'Deseja realmente excluir "${p.name}"?')) return;
                      try {
                        await ctrl.remove(p.id);
                        if (context.mounted) showSnack(context, 'Produto excluído');
                      } catch (e) {
                        if (context.mounted) showSnack(context, '$e');
                      }
                    },
                  ),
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
