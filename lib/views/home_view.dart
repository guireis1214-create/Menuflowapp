import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/auth_controller.dart';
import '../controllers/employees_controller.dart';
import '../controllers/finance_controller.dart';
import '../controllers/orders_controller.dart';
import '../controllers/products_controller.dart';
import '../controllers/stock_controller.dart';
import '../utils/constants.dart';
import 'dashboard_view.dart';
import 'employees_view.dart';
import 'kitchen_view.dart';
import 'payments_view.dart';
import 'products_view.dart';
import 'reports_view.dart';
import 'stock_view.dart';

class _NavItem {
  final String label, title;
  final IconData icon;
  const _NavItem(this.label, this.title, this.icon);
}

// Mesmas abas do sistema original.
const _items = [
  _NavItem('Dashboard', 'Visão geral', Icons.dashboard_outlined),
  _NavItem('Produtos', 'Cardápio digital', Icons.restaurant_menu),
  _NavItem('Estoque', 'Controle de estoque', Icons.inventory_2_outlined),
  _NavItem('Equipe', 'Gerenciamento da equipe', Icons.people_outline),
  _NavItem('Relatórios', 'Relatórios financeiros', Icons.bar_chart),
  _NavItem('Caixa', 'Pagamentos', Icons.attach_money),
  _NavItem('Produção da cozinha', 'Produção da cozinha', Icons.soup_kitchen_outlined),
];

/// Área logada do restaurante. Os controllers moram aqui: ao sair, tudo é descartado
/// (um restaurante nunca vê dado em cache do outro).
class HomeView extends StatefulWidget {
  const HomeView({super.key});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  Widget _page() {
    switch (_index) {
      case 0:
        return DashboardView(onNavigate: _go);
      case 1:
        return const ProductsView();
      case 2:
        return const StockView();
      case 3:
        return const EmployeesView();
      case 4:
        return const ReportsView();
      case 5:
        return const PaymentsView();
      default:
        return const KitchenView();
    }
  }

  Widget _sidebar(bool inDrawer) {
    final auth = context.watch<AuthController>();
    return Container(
      width: 250,
      color: AppColors.navy,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/logo.webp', width: 42, height: 42)),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('MenuFlow', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  Text('GESTÃO RESTAURANTE', style: TextStyle(color: Color(0xFF91A2B9), fontSize: 9, letterSpacing: 1.2)),
                ]),
              ),
            ]),
          ),
          const Padding(padding: EdgeInsets.fromLTRB(22, 0, 22, 8), child: Align(alignment: Alignment.centerLeft, child: Text('MENU PRINCIPAL', style: TextStyle(color: Color(0xFF8293AA), fontSize: 10, letterSpacing: 1.3)))),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (var i = 0; i < _items.length; i++)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: i == _index ? const Color(0xFF2A3C56) : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    border: i == _index ? const Border(left: BorderSide(color: AppColors.orange, width: 3)) : null,
                  ),
                  child: ListTile(
                    dense: true,
                    leading: Icon(_items[i].icon, color: i == _index ? Colors.white : const Color(0xFFB7C4D5), size: 20),
                    title: Text(_items[i].label, style: TextStyle(color: i == _index ? Colors.white : const Color(0xFFB7C4D5), fontSize: 13, fontWeight: FontWeight.w500)),
                    onTap: () {
                      if (inDrawer) Navigator.pop(context);
                      _go(i);
                    },
                  ),
                ),
            ]),
          ),
          const Divider(color: Color(0xFF35455D), height: 1),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              CircleAvatar(radius: 17, backgroundColor: const Color(0xFFF9D7B9), child: Text(_initials(auth.userName), style: const TextStyle(color: Color(0xFF8A4D1B), fontWeight: FontWeight.w800, fontSize: 11))),
              const SizedBox(width: 9),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(auth.userName.isEmpty ? 'Administrador' : auth.userName, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  Text(auth.restaurantName.isEmpty ? 'Gestor do restaurante' : auth.restaurantName, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF9BAABD), fontSize: 10)),
                ]),
              ),
              IconButton(tooltip: 'Sair', icon: const Icon(Icons.logout, color: Color(0xFFAEBBD0), size: 20), onPressed: () => context.read<AuthController>().logout()),
            ]),
          ),
        ]),
      ),
    );
  }

  String _initials(String n) {
    final p = n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (p.isEmpty) return 'AD';
    return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProductsController()),
        ChangeNotifierProvider(create: (_) => StockController()),
        ChangeNotifierProvider(create: (_) => EmployeesController()),
        ChangeNotifierProvider(create: (_) => OrdersController()),
        ChangeNotifierProvider(create: (_) => FinanceController()),
      ],
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 900;
        final auth = context.watch<AuthController>();
        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            toolbarHeight: 72,
            shape: const Border(bottom: BorderSide(color: AppColors.line)),
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('PAINEL DE CONTROLE', style: TextStyle(fontSize: 9, letterSpacing: 1.5, color: AppColors.orange, fontWeight: FontWeight.w800)),
              Text(_items[_index].title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.text)),
            ]),
            actions: [
              if (c.maxWidth > 600) ...[
                const Icon(Icons.circle, size: 8, color: Color(0xFF25B879)),
                const SizedBox(width: 6),
                Text(auth.restaurantName.isEmpty ? 'Operação ativa' : auth.restaurantName, style: const TextStyle(fontSize: 12, color: Color(0xFF617087))),
                const SizedBox(width: 12),
              ],
              CircleAvatar(radius: 17, backgroundColor: AppColors.navy, child: Text(_initials(auth.userName), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
              const SizedBox(width: 16),
            ],
          ),
          drawer: wide ? null : Drawer(width: 250, child: _sidebar(true)),
          body: Row(children: [
            if (wide) _sidebar(false),
            Expanded(child: KeyedSubtree(key: ValueKey(_index), child: _page())),
          ]),
        );
      }),
    );
  }
}
