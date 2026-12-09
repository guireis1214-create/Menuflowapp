import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/auth_controller.dart';
import '../utils/constants.dart';
import 'forgot_password_view.dart';
import 'signup_view.dart';
import 'widgets/common.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});
  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _platform = false; // false = Restaurante, true = Admin MenuFlow
  bool _busy = false, _hide = true;
  String _error = '';

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await context.read<AuthController>().login(_email.text, _pass.text);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF14233A), Color(0xFF243C5C)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Form(
                  key: _form,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: Image.asset('assets/logo.webp', width: 80, height: 80)),
                    gap(8),
                    const Text('MenuFlow', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.navy)),
                    const Text('Gestão inteligente para restaurantes', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                    gap(18),
                    SegmentedButton<bool>(
                      segments: const [ButtonSegment(value: false, label: Text('Restaurante')), ButtonSegment(value: true, label: Text('Admin MenuFlow'))],
                      selected: {_platform},
                      onSelectionChanged: (s) => setState(() {
                        _platform = s.first;
                        _error = '';
                      }),
                    ),
                    gap(18),
                    appField(
                      controller: _email,
                      label: 'Usuário ou e-mail',
                      hint: 'seu@email.com',
                      keyboard: TextInputType.emailAddress,
                      autofill: const [AutofillHints.email],
                      validator: (v) => requiredField(v, 'Informe o e-mail.'),
                    ),
                    gap(),
                    TextFormField(
                      controller: _pass,
                      obscureText: _hide,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => requiredField(v, 'Informe a senha.'),
                      decoration: inputDeco('Senha').copyWith(
                        suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _hide = !_hide)),
                      ),
                    ),
                    if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error, style: const TextStyle(color: AppColors.red, fontSize: 12))),
                    gap(18),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.orange, padding: const EdgeInsets.symmetric(vertical: 16)),
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy ? 'Entrando…' : 'Entrar no sistema'),
                    ),
                    if (!_platform) ...[
                      TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordView())),
                        child: const Text('Esqueci minha senha'),
                      ),
                      const Divider(),
                      gap(6),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupView())),
                        child: const Text('Cadastrar estabelecimento'),
                      ),
                    ] else
                      const Padding(padding: EdgeInsets.only(top: 12), child: Text('Acesso do administrador geral do MenuFlow.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
