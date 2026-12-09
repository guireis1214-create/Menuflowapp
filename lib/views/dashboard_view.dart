import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/finance_controller.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import 'widgets/common.dart';

class DashboardView extends StatefulWidget {
  final void Function(int) onNavigate;
  const DashboardView({super.key, required this.onNavigate});
  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<FinanceController>().load());
  }

  Widget _stat(String label, String value, String note, IconData icon) => AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(child: Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF7C8999)))),
            Container(width: 34, height: 34, decoration: BoxDecoration(color: const Color(0xFFFFF1E5), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: AppColors.orange, size: 18)),
          ]),
          const SizedBox(height: 12),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(note, style: const TextStyle(fontSize: 10, color: Color(0xFF8A97A8))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceController>();
    const shortcuts = [
      (1, Icons.restaurant_menu, 'Cardápio digital', 'Gerencie pratos e preços'),
      (2, Icons.inventory_2_outlined, 'Controle de estoque', 'Acompanhe ingredientes'),
      (3, Icons.people_outline, 'Equipe', 'Gerencie colaboradores'),
      (4, Icons.bar_chart, 'Relatórios financeiros', 'Analise resultados'),
      (5, Icons.attach_money, 'Pagamentos', 'Consulte transações'),
      (6, Icons.soup_kitchen_outlined, 'Produção da cozinha', 'Atualize pedidos'),
    ];
    return AsyncBody(
      loading: f.loading,
      hasData: f.recentOrders.isNotEmpty || f.payments.isNotEmpty || f.dashboard.sales > 0,
      error: f.error,
      onRetry: f.load,
      child: LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 1000 ? 4 : 2;
        final shortCols = c.maxWidth >= 800 ? 3 : 2;
        final d = f.dashboard;
        double cell(int n) => (c.maxWidth - 48 - 14 * (n - 1)) / n;
        return ListView(padding: const EdgeInsets.all(24), children: [
          const Text('Bom dia, Administrador 👋', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const Text('Acompanhe o desempenho e a operação do seu restaurante.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 20),
          Wrap(spacing: 14, runSpacing: 14, children: [
            for (final w in [
              _stat('Vendas registradas', money(d.sales), 'Total recebido em pagamentos', Icons.attach_money),
              _stat('Pedidos em aberto', '${d.openOrders}', 'Aguardando ou em preparo', Icons.receipt_long),
              _stat('Estoque baixo', '${d.lowStock}', d.lowStock > 0 ? 'Itens precisam de reposição' : 'Tudo dentro do nível mínimo', Icons.inventory_2_outlined),
              _stat('Equipe ativa', '${d.activeEmployees}', 'Colaboradores ativos', Icons.people_outline),
            ])
              SizedBox(width: cell(cols), child: w),
          ]),
          const SizedBox(height: 24),
          const Text('Acesso rápido', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const Text('Entre diretamente nos módulos principais', style: TextStyle(color: AppColors.muted, fontSize: 11)),
          const SizedBox(height: 12),
          Wrap(spacing: 14, runSpacing: 14, children: [
              for (final s in shortcuts)
                SizedBox(width: cell(shortCols), child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: () => widget.onNavigate(s.$1),
                  child: AppCard(
                    child: Row(children: [
                      Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFFFF1E5), borderRadius: BorderRadius.circular(11)), child: Icon(s.$2, color: AppColors.orange)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.$3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text(s.$4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                      ])),
                    ]),
                  ),
                )),
          ]),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Pedidos recentes', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            TextButton(onPressed: () => widget.onNavigate(6), child: const Text('Ver produção →')),
          ]),
          const SizedBox(height: 6),
          AppCard(
            child: f.recentOrders.isEmpty
                ? const EmptyBox('Nenhum pedido cadastrado.')
                : Column(children: [
                    for (final o in f.recentOrders.take(4))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: const Color(0xFFF3F5F8), borderRadius: BorderRadius.circular(8)), child: Text('#${o.id}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11))),
                        title: Text(o.customer, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        subtitle: Text(o.items, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          StatusPill(o.status, kind: o.status == 'Aguardando' ? PillKind.warn : (o.status == 'Em preparo' ? PillKind.prep : PillKind.ok)),
                          Text(money(o.total), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
          ),
        ]);
      }),
    );
  }
}
