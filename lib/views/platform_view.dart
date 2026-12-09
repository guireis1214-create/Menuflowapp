import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/auth_controller.dart';
import '../controllers/platform_controller.dart';
import '../models/restaurant.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import 'widgets/common.dart';
import 'widgets/restaurant_map_card.dart';

/// Painel do administrador geral: aprova, rejeita (com motivo) ou suspende restaurantes.
class PlatformView extends StatelessWidget {
  const PlatformView({super.key});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(create: (_) => PlatformController(), child: const _PlatformBody());
}

class _PlatformBody extends StatefulWidget {
  const _PlatformBody();
  @override
  State<_PlatformBody> createState() => _PlatformBodyState();
}

class _PlatformBodyState extends State<_PlatformBody> {
  String _filter = 'Todos', _q = '';
  bool _firstLoad = true;
  static const _tabs = ['Todos', 'Pendente', 'Aprovado', 'Suspenso', 'Rejeitado'];
  static const _tabLabel = {'Todos': 'Todos', 'Pendente': 'Pendentes', 'Aprovado': 'Aprovados', 'Suspenso': 'Suspensos', 'Rejeitado': 'Rejeitados'};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final c = context.read<PlatformController>();
      await c.load();
      if (mounted && _firstLoad) {
        setState(() {
          _firstLoad = false;
          if (c.items.any((r) => r.status == 'Pendente')) _filter = 'Pendente';
        });
      }
    });
  }

  PillKind _kind(String s) => switch (s) { 'Pendente' => PillKind.warn, 'Aprovado' => PillKind.ok, 'Suspenso' || 'Rejeitado' => PillKind.off, _ => PillKind.info };

  void _details(PlatformRestaurant r) {
    Widget row(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 130, child: Text(k, style: const TextStyle(color: AppColors.muted, fontSize: 12))), Expanded(child: Text(v.isEmpty ? '—' : v, style: const TextStyle(fontSize: 13)))]));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: Text(r.name),
        content: SizedBox(width: 520, child: Column(mainAxisSize: MainAxisSize.min, children: [
          row('Status', r.status), row('CNPJ', r.cnpj), row('Responsável', r.owner), row('CPF do responsável', r.cpfMasked), row('E-mail', r.email), row('Telefone', r.phone), row('Endereço', r.address),
          row('Cadastro em', dateTimeBr(r.createdAt)), row('Última análise', r.reviewedAt == null ? '' : dateTimeBr(r.reviewedAt)), row('Observação', r.reviewNote),
          const SizedBox(height: 14),
          RestaurantMapCard(restaurant: r),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))],
      ),
    );
  }

  Future<void> _act(PlatformRestaurant r, String status) async {
    final ctrl = context.read<PlatformController>();
    final verb = status == 'Aprovado' ? (r.status == 'Suspenso' ? 'Reativar' : 'Aprovar') : {'Rejeitado': 'Rejeitar', 'Suspenso': 'Suspender', 'Pendente': 'Reabrir análise'}[status]!;
    final msg = {
      'Aprovado': 'O responsável será avisado por e-mail e poderá entrar no sistema.',
      'Pendente': 'O cadastro volta para a fila de análise.',
      'Suspenso': 'O acesso é bloqueado imediatamente, inclusive para quem já está logado.',
      'Rejeitado': 'O responsável não poderá entrar no sistema.',
    }[status]!;
    final needNote = status == 'Rejeitado', askNote = needNote || status == 'Suspenso';
    final note = TextEditingController();
    String? err;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          title: Text('$verb estabelecimento?'),
          content: SizedBox(width: 520, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${r.cnpj} · ${r.email}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 10),
            Text(msg),
            if (status == 'Aprovado') ...[
              const SizedBox(height: 14),
              RestaurantMapCard(restaurant: r, subtitle: 'Confira onde fica antes de aprovar'),
            ],
            if (askNote) ...[
              const SizedBox(height: 12),
              TextField(controller: note, maxLength: 500, maxLines: 2, decoration: inputDeco(needNote ? 'Motivo da rejeição *' : 'Motivo (opcional)').copyWith(errorText: err)),
            ],
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                if (needNote && note.text.trim().length < 3) {
                  set(() => err = 'Informe o motivo da rejeição.');
                  return;
                }
                try {
                  await ctrl.setStatus(r.id, status, note.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) showSnack(context, '${r.name}: ${status.toLowerCase()}');
                } catch (e) {
                  if (ctx.mounted) showSnack(ctx, '$e');
                }
              },
              child: Text(verb),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _actions(PlatformRestaurant r) {
    Widget b(String label, String st, {Color? color}) => OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: color, visualDensity: VisualDensity.compact), onPressed: () => _act(r, st), child: Text(label));
    switch (r.status) {
      case 'Pendente':
        return [b('Aprovar', 'Aprovado', color: AppColors.green), b('Rejeitar', 'Rejeitado', color: AppColors.red)];
      case 'Aprovado':
        return [b('Suspender', 'Suspenso', color: const Color(0xFFB77A16))];
      case 'Suspenso':
        return [b('Reativar', 'Aprovado', color: AppColors.green)];
      case 'Rejeitado':
        return [b('Reabrir análise', 'Pendente'), b('Aprovar', 'Aprovado', color: AppColors.green)];
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlatformController>();
    int count(String s) => s == 'Todos' ? c.items.length : c.items.where((r) => r.status == s).length;
    final q = _q.trim().toLowerCase();
    final qa = q.replaceAll(RegExp(r'[^0-9a-z]'), '');
    final list = c.items.where((r) => (_filter == 'Todos' || r.status == _filter) && (q.isEmpty || [r.name, r.owner, r.email, r.city].any((x) => x.toLowerCase().contains(q)) || (qa.isNotEmpty && r.cnpj.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toLowerCase().contains(qa)))).toList();
    if (_filter == 'Pendente') list.sort((a, b) => a.id - b.id); // fila: mais antigos primeiro
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Row(children: [
          Image.asset('assets/logo.webp', width: 38, height: 38),
          const SizedBox(width: 10),
          const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('MenuFlow — Central', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)), Text('Administração geral', style: TextStyle(fontSize: 11, color: AppColors.muted))]),
        ]),
        actions: [
          IconButton(tooltip: 'Atualizar', icon: const Icon(Icons.refresh), onPressed: c.load),
          TextButton(onPressed: () => context.read<AuthController>().logout(), child: const Text('Sair')),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncBody(
        loading: c.loading,
        hasData: c.items.isNotEmpty,
        error: c.error,
        onRetry: c.load,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              const Text('Administração MenuFlow', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const Text('Aprove, rejeite ou suspenda estabelecimentos. Cada restaurante só enxerga os próprios dados.', style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in _tabs) ChoiceChip(label: Text('${_tabLabel[t]} (${count(t)})'), selected: _filter == t, onSelected: (_) => setState(() => _filter = t)),
              ]),
              const SizedBox(height: 12),
              TextField(decoration: inputDeco('Buscar nome, e-mail ou CNPJ').copyWith(prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _q = v)),
              const SizedBox(height: 12),
              if (list.isEmpty) AppCard(child: EmptyBox(q.isNotEmpty ? 'Nada encontrado para esta busca.' : 'Nenhum estabelecimento nesta lista.')),
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [Expanded(child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))), StatusPill(r.status, kind: _kind(r.status))]),
                      const SizedBox(height: 4),
                      Text('${r.owner} · ${r.email}', style: const TextStyle(fontSize: 12)),
                      Text('CNPJ ${r.cnpj.isEmpty ? '—' : r.cnpj} · ${[r.city, r.state].where((x) => x.isNotEmpty).join('/')} · cadastro ${dateTimeBr(r.createdAt)}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      if (r.reviewNote.isNotEmpty) Text('Obs.: ${r.reviewNote}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [..._actions(r), TextButton(onPressed: () => _details(r), child: const Text('Detalhes'))]),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
