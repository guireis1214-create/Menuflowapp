# Documentação técnica — MenuFlow Flutter

## Visão geral
App Flutter (web e Android) que consome a API REST do MenuFlow (FastAPI + SQLite).
Fluxo: **View** (tela) → **Controller** (`ChangeNotifier`, regra de negócio) → **ApiService** (HTTP) → **Backend** → **SQLite**.

## Camadas
- `models/`: classes com `fromJson`/`toJson` (tolerantes a null e a tipos diferentes, ex.: `available` vem 0/1).
- `controllers/`: `AuthController` (sessão, login, cadastro, recuperação), `ProductsController`, `StockController`, `EmployeesController`, `OrdersController`, `FinanceController` (dashboard + caixa + relatórios), `PlatformController` (admin geral). Usam o mixin `SafeNotifier` para não notificar depois de descartados.
- `views/`: telas. `home_view.dart` monta a barra lateral (menu em gaveta no celular) e cria os controllers da sessão — ao sair, são descartados.
- `services/`: `ApiService` (token Bearer, tradução de erros do FastAPI em `ApiException` com mensagem e erros por campo), `CepService` (ViaCEP).
- `utils/`: validadores (CPF, CNPJ numérico e alfanumérico, CEP, e-mail), máscaras e formatação (R$, datas).

## Autenticação e permissões
- `POST /api/login` devolve token assinado (12 h) e o papel: `restaurant` ou `platform`. O app guarda o token (SharedPreferences) e abre a área correspondente (`AuthGate` em `main.dart`).
- O servidor confere a cada requisição se o restaurante está **Aprovado**; se não, devolve 401/403 (o app volta ao login em caso de 401).
- Recuperação de senha: `POST /api/password/forgot` (envia código de 6 dígitos, válido 15 min, 5 tentativas) e `POST /api/password/reset`.

## Segurança
Senhas com PBKDF2 (240 mil iterações), token HMAC, validação repetida no servidor, `restaurant_id` sempre vindo do token, CPF mascarado no painel do admin.

## Validações
CPF/CEP/telefone: campo só aceita dígitos e aplica máscara. CNPJ aceita letras (formato alfanumérico). Erros do servidor aparecem no campo correspondente.

## Pendências
Login com Google/Facebook e integração com Google Maps (localização, rotas e busca de endereços).
