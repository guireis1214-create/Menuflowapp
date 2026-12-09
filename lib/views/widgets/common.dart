import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/constants.dart';

void showSnack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirmDialog(BuildContext context, String title, String message) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmar')),
      ],
    ),
  );
  return r == true;
}

/// Cartão branco com borda, igual aos painéis do sistema original.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: AppColors.line)),
        child: child,
      );
}

enum PillKind { ok, warn, off, info, prep }

class StatusPill extends StatelessWidget {
  final String text;
  final PillKind kind;
  const StatusPill(this.text, {super.key, this.kind = PillKind.ok});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      PillKind.ok => (const Color(0xFFE9F8F0), const Color(0xFF16875A)),
      PillKind.warn => (const Color(0xFFFFF4DF), const Color(0xFFB77A16)),
      PillKind.off => (const Color(0xFFFFF0EE), const Color(0xFFCB4848)),
      PillKind.info => (const Color(0xFFEEF1F6), const Color(0xFF66758A)),
      PillKind.prep => (const Color(0xFFEAF2FF), const Color(0xFF4777C8)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class EmptyBox extends StatelessWidget {
  final String message;
  const EmptyBox(this.message, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))),
      );
}

/// Mostra "carregando", erro com botão de tentar de novo, ou o conteúdo.
class AsyncBody extends StatelessWidget {
  final bool loading;
  final bool hasData;
  final String? error;
  final VoidCallback onRetry;
  final Widget child;
  const AsyncBody({super.key, required this.loading, required this.hasData, required this.error, required this.onRetry, required this.child});

  @override
  Widget build(BuildContext context) {
    if (loading && !hasData) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Erro ao carregar: $error', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Tentar de novo')),
        ]),
      );
    }
    return child;
  }
}

InputDecoration inputDeco(String label, {String? hint, String? helper}) => InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: AppColors.line)),
    );

/// Campo de texto padrão do app.
Widget appField({
  required TextEditingController controller,
  required String label,
  String? hint,
  TextInputType? keyboard,
  String? Function(String?)? validator,
  List<TextInputFormatter>? formatters,
  int maxLines = 1,
  bool obscure = false,
  ValueChanged<String>? onChanged,
  Iterable<String>? autofill,
  String? helper,
}) =>
    TextFormField(
      controller: controller,
      keyboardType: keyboard,
      validator: validator,
      inputFormatters: formatters,
      maxLines: maxLines,
      obscureText: obscure,
      onChanged: onChanged,
      autofillHints: autofill,
      decoration: inputDeco(label, hint: hint, helper: helper),
    );

Widget gap([double h = 14]) => SizedBox(height: h);

/// Dropdown simples (valor inicial fixo; guarda a escolha via onChanged).
Widget appDropdown({required String label, required String initial, required List<String> options, required ValueChanged<String> onChanged}) =>
    DropdownButtonFormField<String>(
      initialValue: options.contains(initial) ? initial : options.first,
      items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o))],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
      decoration: inputDeco(label),
    );

/// Moldura de diálogo de formulário com Salvar/Cancelar.
Future<void> formDialog({
  required BuildContext context,
  required String title,
  required GlobalKey<FormState> formKey,
  required List<Widget> children,
  required Future<void> Function() onSave,
}) {
  return showDialog(
    context: context,
    builder: (ctx) {
      var saving = false;
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: children))),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setState(() => saving = true);
                      try {
                        await onSave();
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        if (ctx.mounted) {
                          setState(() => saving = false);
                          showSnack(ctx, '$e');
                        }
                      }
                    },
              child: Text(saving ? 'Salvando…' : 'Salvar informações'),
            ),
          ],
        ),
      );
    },
  );
}

String? requiredField(String? v, [String msg = 'Campo obrigatório.']) => (v == null || v.trim().isEmpty) ? msg : null;
