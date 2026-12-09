import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'controllers/auth_controller.dart';
import 'utils/constants.dart';
import 'views/home_view.dart';
import 'views/login_view.dart';
import 'views/platform_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MenuFlowApp());
}

class MenuFlowApp extends StatelessWidget {
  const MenuFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthController()..restore(),
      child: MaterialApp(
        title: 'MenuFlow',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.orange, primary: AppColors.orange),
          scaffoldBackgroundColor: AppColors.bg,
          fontFamily: 'Roboto',
          appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: AppColors.text, elevation: 0),
        ),
        home: const AuthGate(),
      ),
    );
  }
}

/// Decide a tela: carregando -> login -> painel do admin geral ou área do restaurante.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!auth.loggedIn) return const LoginView();
    return auth.isPlatform ? const PlatformView() : const HomeView();
  }
}
