# MenuFlow — gestão multi-restaurantes (v2.1)

## Fluxo de cadastro e acesso
1. O restaurante clica em **Cadastrar estabelecimento** e informa: nome, **CNPJ**, responsável, **CPF** do responsável, telefone, **CEP/endereço**, e-mail e senha.
2. O sistema valida CNPJ, CPF e CEP e bloqueia duplicidades (e-mail, CNPJ e CPF).
3. Não há confirmação de e-mail: o cadastro é salvo na hora.
4. Ao cadastrar (sem confirmação de e-mail), o cadastro já fica **Pendente**. O **administrador geral** aprova, rejeita (com motivo) ou suspende. O responsável é avisado por e-mail.
5. Só restaurantes **Aprovados** conseguem entrar. Cada usuário pertence a um único `restaurant_id`.

Status: `Pendente` → `Aprovado` ⇄ `Suspenso` · `Pendente` → `Rejeitado` (pode ser reaberto).

## Validações
- **CPF**: dígitos verificadores. **CNPJ**: módulo 11, aceitando o **CNPJ alfanumérico** (em vigor desde jul/2026). **CEP**: 8 dígitos + consulta ao ViaCEP (preenche o endereço; se o ViaCEP estiver fora do ar, o cadastro **não** é bloqueado).
- A validação roda no navegador (feedback imediato) e **de novo no servidor** (que é quem vale).
- Duplicidade: além da checagem na aplicação, há índices únicos no banco para CNPJ e CPF.

## Variáveis de ambiente (Render → Environment)
| Variável | Para quê |
|---|---|
| `SECRET_KEY` | Obrigatória. String aleatória longa e fixa entre deploys (assina os logins). |
| `PLATFORM_ADMIN_EMAIL` / `PLATFORM_ADMIN_PASSWORD` | Login do administrador geral. Sem elas, o painel de aprovação fica desativado. Não há senha padrão. |
| `RESEND_API_KEY` + `MAIL_FROM` | **Recomendado** para e-mails (API HTTPS). Ex.: `MenuFlow <no-reply@seudominio.com>` (domínio verificado no Resend). |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD` + `MAIL_FROM` | Alternativa via SMTP. Atenção: o plano gratuito do Render costuma bloquear portas SMTP; prefira o Resend. |
| `DATABASE_PATH` | Caminho do SQLite. Com Persistent Disk: `/var/data/menuflow.db`. |
| `ALLOWED_ORIGINS` | Opcional. O front é servido pelo próprio app, então CORS fica **desligado** por padrão. |
| `EXPOSE_DEV_CODE=1` | **Só para testes locais**: devolve o código na resposta quando não há provedor de e-mail. Nunca use em produção. |
| `CEP_LOOKUP=0` | Desliga a consulta ao ViaCEP no servidor (usado nos testes). |

Sem provedor de e-mail configurado, o código é apenas escrito no **log do servidor** (nenhum usuário consegue confirmar o cadastro). Confirme em `/api/health` (campo `email_provider`: `resend`, `smtp` ou `console`).

## Isolamento entre restaurantes
- Toda rota privada exige token assinado; o `restaurant_id` vem **do token**, nunca do corpo da requisição.
- Todas as consultas, edições e exclusões filtram por `restaurant_id`; IDs de outro restaurante retornam 404.
- A cada requisição o servidor confere se o restaurante ainda está **Aprovado** e o usuário ativo — suspender bloqueia na hora, mesmo com login aberto.
- O administrador geral não acessa o painel operacional, e os restaurantes não acessam o painel do administrador. O CPF é exibido mascarado no painel.
- Registros antigos (sem `restaurant_id`) vão para um único "Restaurante legado" e nunca para um restaurante real.

## Banco e persistência
SQLite em `DATABASE_PATH`. No Render gratuito o disco é efêmero: para manter os dados configure um Persistent Disk e `DATABASE_PATH=/var/data/menuflow.db`. Não use em várias instâncias; para escalar, migre para PostgreSQL. **Faça backup do banco antes de publicar esta versão** — a inicialização adiciona colunas e índices automaticamente (restaurantes já existentes ficam com e-mail como confirmado).

## Rodar e testar
```
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000

pip install -r requirements-dev.txt
pytest -q          # cadastro, código, duplicidade, aprovação e isolamento entre restaurantes
```
