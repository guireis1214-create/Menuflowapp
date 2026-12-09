import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/auth_controller.dart';
import '../services/api_service.dart';
import '../services/cep_service.dart';
import '../utils/constants.dart';
import '../utils/masks.dart';
import '../utils/validators.dart';
import 'widgets/common.dart';

/// Cadastro de estabelecimento (mesmos campos e validações do sistema original).
class SignupView extends StatefulWidget {
  const SignupView({super.key});
  @override
  State<SignupView> createState() => _SignupViewState();
}

class _SignupViewState extends State<SignupView> {
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _c = {
    for (final n in ['name', 'cnpj', 'owner', 'cpf', 'phone', 'cep', 'street', 'number', 'complement', 'district', 'city', 'email', 'password', 'password2']) n: TextEditingController(),
  };
  String _uf = '';
  Map<String, String> _serverErrors = {}; // erros que vieram do servidor, por campo
  String _error = '', _cepMsg = '';
  bool _busy = false;
  int _cepSeq = 0;

  /// Junta a regra local com o erro vindo do servidor (se houver).
  String? Function(String?) _rule(String name, String? Function(String) local) => (v) => local(v ?? '') ?? _serverErrors[name];

  void _clearServer(String name) {
    if (_serverErrors.containsKey(name)) _serverErrors = {..._serverErrors}..remove(name);
  }

  Future<void> _lookupCep(String value) async {
    final cep = onlyDigits(value);
    if (cep.length != 8 || !cepOk(cep)) return;
    final seq = ++_cepSeq;
    final r = await CepService.lookup(cep);
    if (!mounted || seq != _cepSeq) return;
    if (r == null) {
      setState(() => _cepMsg = 'Não foi possível consultar o CEP agora. Preencha o endereço manualmente.');
    } else if (r.isEmpty) {
      setState(() => _cepMsg = 'CEP não encontrado.');
    } else {
      setState(() {
        _cepMsg = '';
        if (r['street']!.isNotEmpty) _c['street']!.text = r['street']!;
        if (r['district']!.isNotEmpty) _c['district']!.text = r['district']!;
        if (r['city']!.isNotEmpty) _c['city']!.text = r['city']!;
        if (kUfs.contains(r['state'])) _uf = r['state']!;
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _serverErrors = {};
      _error = '';
    });
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = context.read<AuthController>();
    final data = {
      'name': _c['name']!.text.trim(),
      'cnpj': _c['cnpj']!.text,
      'owner': _c['owner']!.text.trim(),
      'cpf': onlyDigits(_c['cpf']!.text),
      'phone': _c['phone']!.text,
      'cep': onlyDigits(_c['cep']!.text),
      'street': _c['street']!.text.trim(),
      'number': _c['number']!.text.trim(),
      'complement': _c['complement']!.text.trim(),
      'district': _c['district']!.text.trim(),
      'city': _c['city']!.text.trim(),
      'state': _uf,
      'email': _c['email']!.text.trim().toLowerCase(),
      'password': _c['password']!.text,
    };
    try {
      final msg = await auth.register(data);
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: AppColors.green, size: 48),
          title: const Text('Cadastro enviado!'),
          content: Text(msg),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
        ),
      );
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _serverErrors = e.fields;
      });
      _form.currentState?.validate(); // mostra os erros por campo
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: AppColors.orange)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastrar estabelecimento')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _section('Estabelecimento'),
                appField(controller: _c['name']!, label: 'Nome do restaurante *', validator: _rule('name', (v) => v.trim().length < 2 ? 'Informe o nome do restaurante.' : null),),
                gap(),
                appField(
                  controller: _c['cnpj']!,
                  label: 'CNPJ *',
                  hint: '00.000.000/0000-00',
                  formatters: [MaskFormatter(maskCnpj)],
                  validator: _rule('cnpj', (v) => v.trim().isEmpty ? 'Informe o CNPJ.' : (cnpjOk(v) ? null : 'CNPJ inválido. Confira os números.')),
                  onChanged: (_) => _clearServer('cnpj'),
                ),
                _section('Responsável'),
                appField(controller: _c['owner']!, label: 'Nome do responsável *', validator: _rule('owner', (v) => v.trim().length < 2 ? 'Informe o nome do responsável.' : null)),
                gap(),
                appField(
                  controller: _c['cpf']!,
                  label: 'CPF do responsável *',
                  hint: '000.000.000-00',
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly, MaskFormatter(maskCpf)], // só números
                  validator: _rule('cpf', (v) => v.trim().isEmpty ? 'Informe o CPF.' : (cpfOk(v) ? null : 'CPF inválido. Confira os números.')),
                  onChanged: (_) => _clearServer('cpf'),
                ),
                gap(),
                appField(
                  controller: _c['phone']!,
                  label: 'Telefone',
                  hint: '(00) 00000-0000',
                  keyboard: TextInputType.phone,
                  formatters: [FilteringTextInputFormatter.digitsOnly, MaskFormatter(maskPhone)],
                ),
                _section('Endereço'),
                appField(
                  controller: _c['cep']!,
                  label: 'CEP *',
                  hint: '00000-000',
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly, MaskFormatter(maskCep)],
                  helper: _cepMsg.isEmpty ? null : _cepMsg,
                  validator: _rule('cep', (v) => v.trim().isEmpty ? 'Informe o CEP.' : (cepOk(v) ? null : 'CEP inválido.')),
                  onChanged: (v) {
                    _clearServer('cep');
                    _lookupCep(v);
                  },
                ),
                gap(),
                appField(controller: _c['street']!, label: 'Rua / Avenida *', validator: _rule('street', (v) => v.trim().length < 2 ? 'Informe a rua ou avenida.' : null)),
                gap(),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: appField(controller: _c['number']!, label: 'Número *', validator: _rule('number', (v) => v.trim().isEmpty ? 'Informe o número (ou S/N).' : null))),
                  const SizedBox(width: 12),
                  Expanded(child: appField(controller: _c['complement']!, label: 'Complemento')),
                ]),
                gap(),
                appField(controller: _c['district']!, label: 'Bairro'),
                gap(),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 2, child: appField(controller: _c['city']!, label: 'Cidade *', validator: _rule('city', (v) => v.trim().length < 2 ? 'Informe a cidade.' : null))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('uf$_uf'),
                      initialValue: _uf.isEmpty ? null : _uf,
                      items: [for (final u in kUfs) DropdownMenuItem(value: u, child: Text(u))],
                      onChanged: (v) => _uf = v ?? '',
                      validator: (v) => (v == null || v.isEmpty) ? 'Selecione.' : _serverErrors['state'],
                      decoration: inputDeco('UF *'),
                    ),
                  ),
                ]),
                _section('Acesso ao sistema'),
                appField(
                  controller: _c['email']!,
                  label: 'E-mail de acesso *',
                  keyboard: TextInputType.emailAddress,
                  validator: _rule('email', (v) => v.trim().isEmpty ? 'Informe o e-mail.' : (emailOk(v) ? null : 'E-mail inválido.')),
                  onChanged: (_) => _clearServer('email'),
                ),
                gap(),
                appField(controller: _c['password']!, label: 'Senha (mínimo 8 caracteres) *', obscure: true, validator: _rule('password', (v) => v.length < 8 ? 'Use no mínimo 8 caracteres.' : null)),
                gap(),
                appField(controller: _c['password2']!, label: 'Confirmar senha *', obscure: true, validator: (v) => v != _c['password']!.text ? 'As senhas não coincidem.' : null),
                if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error, style: const TextStyle(color: AppColors.red, fontSize: 12))),
                gap(20),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.orange, padding: const EdgeInsets.symmetric(vertical: 16)),
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Enviando…' : 'Cadastrar'),
                ),
                gap(30),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
