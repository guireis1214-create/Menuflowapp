import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:menuflow/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('sem sessão salva, o app abre na tela de login', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MenuFlowApp());
    await tester.pumpAndSettle();
    expect(find.text('Entrar no sistema'), findsOneWidget);
    expect(find.text('Cadastrar estabelecimento'), findsOneWidget);
  });

  testWidgets('login exige e-mail e senha', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MenuFlowApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Entrar no sistema'));
    await tester.tap(find.text('Entrar no sistema'));
    await tester.pump();
    expect(find.text('Informe o e-mail.'), findsOneWidget);
    expect(find.text('Informe a senha.'), findsOneWidget);
  });

  testWidgets('campo de CPF no cadastro só aceita números', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MenuFlowApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cadastrar estabelecimento'));
    await tester.tap(find.text('Cadastrar estabelecimento'));
    await tester.pumpAndSettle();
    final cpf = find.widgetWithText(TextFormField, 'CPF do responsável *');
    await tester.enterText(cpf, 'abc52998224725xyz');
    expect(tester.widget<TextFormField>(cpf).controller!.text, '529.982.247-25');
  });
}
