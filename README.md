# MenuFlow — app Flutter (web + Android)

Versão Flutter do projeto **MenuFlow (gestão multi-restaurantes)**. O app usa o **mesmo backend e o mesmo banco** do projeto original (FastAPI + SQLite, pasta `backend/`), com as mesmas regras:

- Cadastro de estabelecimento com **CNPJ (inclusive alfanumérico), CPF, CEP (ViaCEP)** validados; CPF/CEP/telefone só aceitam números.
- Bloqueio de e-mail, CNPJ e CPF duplicados (no app e no servidor).
- Cadastro nasce **Pendente**; o **administrador geral** aprova, rejeita (com motivo) ou suspende. Só restaurante **Aprovado** entra.
- Cada restaurante só vê os próprios dados.
- Abas iguais ao original: Dashboard, Produtos, Estoque, Equipe, Relatórios, Caixa, Produção da cozinha.
- Extra pedido no trabalho: **recuperação de senha** por código enviado por e-mail.

## Como rodar

Pré-requisitos: Flutter (versão estável recente, Dart ≥ 3.9) e Python 3.10+.

### 1) Gerar as pastas android/web (uma vez só)
Dentro da pasta do projeto:
```
flutter create --platforms=android,web --project-name menuflow .
flutter pub get
```
(o comando não apaga o `lib/`, o `pubspec.yaml` nem o `test/`.)

### 2) Subir o backend
```
cd backend
pip install -r requirements.txt
# Windows (PowerShell):
$env:SECRET_KEY="uma-chave-longa-qualquer"
$env:PLATFORM_ADMIN_EMAIL="admin@menuflow.com"
$env:PLATFORM_ADMIN_PASSWORD="SuaSenhaAdmin#1"
$env:ALLOWED_ORIGINS="*"          # libera o Flutter web em modo desenvolvimento
$env:EXPOSE_DEV_CODE="1"          # só em testes: mostra o código de recuperação na tela (sem e-mail configurado)
uvicorn main:app --host 0.0.0.0 --port 8000
```
(Linux/Mac: use `export NOME=valor`.) O login do administrador geral é o e-mail/senha definidos acima.

### 3) Rodar o app
- **Web:** `flutter run -d chrome`  (usa `http://localhost:8000`)
- **Android (emulador):** `flutter run`  (usa `http://10.0.2.2:8000`)
- **Celular real / backend no Render:** `flutter run --dart-define=API_URL=https://SEU-APP.onrender.com`

### Publicar no Render (web)
`flutter build web` e copie o conteúdo de `build/web/` para dentro de `backend/frontend/` (substituindo o front antigo). O próprio backend serve o app e o endereço da API é detectado sozinho.

## Fluxo para testar
1. Abra o app → **Cadastrar estabelecimento** → preencha e envie (fica *Pendente*).
2. Troque para **Admin MenuFlow**, entre com o e-mail/senha do admin → aprove o cadastro.
3. Volte em **Restaurante** e entre com o e-mail/senha do cadastro.

## Estrutura (padrão MVC pedido)
```
lib/
  models/       dados (Product, StockItem, Employee, OrderModel, Payment, ...)
  views/        telas e componentes (login, cadastro, dashboard, produtos, ...)
  controllers/  lógica de negócio (ChangeNotifier + Provider)
  services/     ApiService (backend), CepService (ViaCEP)
  utils/        validadores, máscaras, formatação, constantes
backend/        API FastAPI + SQLite (projeto original + recuperação de senha)
test/           testes do app Flutter
```

## Testes
```
flutter test                      # app (validadores, máscaras, modelos, login, tela)
cd backend && pip install -r requirements-dev.txt && pytest -q    # API (13 testes)
```

## Requisitos do trabalho × situação
| Requisito | Situação |
|---|---|
| App Flutter | ✅ |
| Arquitetura models / views / controllers / services / utils | ✅ |
| Banco de dados (SQLite) | ✅ SQLite no servidor (`backend/`), igual ao original |
| Login, cadastro, recuperação de senha | ✅ |
| Login com Google/Facebook | ⏳ fica para depois (exige configurar projeto no Google Cloud/Firebase) |
| Google Maps (localização, rotas, busca) | ⏳ fica para depois (exige chave de API) |
| UX limpa, igual ao sistema original | ✅ |
| Segurança (senha com hash, token assinado, isolamento por restaurante) | ✅ no backend |
| Android + Web | ✅ (código único) |
| Acessibilidade | Widgets Material (rótulos, contraste, tooltips). Não houve auditoria completa. |
| Testes unitários / integração | ✅ Flutter (unitários e de widget) + backend (integração da API) |

## Mapa (Google Maps) na aprovação de restaurantes
No painel do administrador geral, ao **Aprovar** (ou abrir **Detalhes**) aparece o Google Maps com a localização do restaurante.
- Botões no cabeçalho do mapa: minimizar/restaurar e aumentar/diminuir. No mapa: zoom + / − e centralizar.
- Endereço -> coordenadas: Nominatim (OpenStreetMap), tentando rua+número, rua, CEP e por fim a cidade.

### Configurar a chave do Google Maps
1. Em console.cloud.google.com crie um projeto e ative o faturamento (há crédito mensal gratuito).
2. Ative **Maps SDK for Android** e **Maps JavaScript API** e crie uma chave em *Credenciais*.
3. Troque `COLE_SUA_CHAVE_AQUI` em `android/app/src/main/AndroidManifest.xml` e em `web/index.html`.
4. Rode `flutter pub get` e depois `flutter run`.
Não publique a chave em repositório público; restrinja a chave no Google Cloud.
