import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/auth_controller.dart';
import '../utils/constants.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

/// Recuperação de senha em 2 passos: (1) e-mail -> recebe código; (2) código + nova senha.
class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key});
  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  int _step = 1;
  bool _busy = false;
  String _error = '', _info = '';

  Future<void> _run(Future<void> Function() job) async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sendCode() => _run(() async {
        final auth = context.read<AuthController>();
        final r = await auth.forgotPassword(_email.text);
        setState(() {
          _step = 2;
          _info = r.message + (r.devCode != null ? '\n(Modo de teste: código ${r.devCode})' : '');
        });
      });

  Future<void> _reset() => _run(() async {
        final auth = context.read<AuthController>();
        final msg = await auth.resetPassword(_email.text, onlyDigits(_code.text), _pass.text);
        if (!mounted) return;
        showSnack(context, msg);
        Navigator.pop(context);
      });

  @override
  void dispose() {
    for (final c in [_email, _code, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar senha')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_step == 1 ? 'Informe o e-mail do cadastro. Enviaremos um código de 6 dígitos.' : _info, style: const TextStyle(color: AppColors.muted)),
                gap(),
                appField(
                  controller: _email,
                  label: 'E-mail',
                  keyboard: TextInputType.emailAddress,
                  validator: (v) => emailOk(v ?? '') ? null : 'E-mail inválido.',
                ),
                if (_step == 2) ...[
                  gap(),
                  appField(
                    controller: _code,
                    label: 'Código de 6 dígitos',
                    keyboard: TextInputType.number,
                    validator: (v) => onlyDigits(v ?? '').length == 6 ? null : 'Digite os 6 dígitos.',
                  ),
                  gap(),
                  appField(controller: _pass, label: 'Nova senha (mínimo 8 caracteres)', obscure: true, validator: (v) => (v ?? '').length < 8 ? 'Use no mínimo 8 caracteres.' : null),
                  gap(),
                  appField(controller: _pass2, label: 'Confirmar nova senha', obscure: true, validator: (v) => v != _pass.text ? 'As senhas não coincidem.' : null),
                ],
                if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error, style: const TextStyle(color: AppColors.red, fontSize: 12))),
                gap(18),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.orange, padding: const EdgeInsets.symmetric(vertical: 16)),
                  onPressed: _busy ? null : (_step == 1 ? _sendCode : _reset),
                  child: Text(_busy ? 'Aguarde…' : (_step == 1 ? 'Enviar código' : 'Redefinir senha')),
                ),
                if (_step == 2) TextButton(onPressed: _busy ? null : _sendCode, child: const Text('Reenviar código')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
