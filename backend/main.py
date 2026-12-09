import os, re, time, sqlite3, hashlib, hmac, secrets, json, base64
from contextlib import contextmanager
from pathlib import Path
from datetime import datetime, timezone, timedelta
from typing import Optional, Literal
from fastapi import FastAPI, HTTPException, Depends, Header, BackgroundTasks
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

import mailer
from validators import (only_digits, clean_cnpj, valid_cpf, valid_cnpj, valid_cep_format,
                        lookup_cep, mask_cpf, fmt_cnpj, fmt_cep)

ROOT = Path(__file__).resolve().parent
DB = Path(os.getenv("DATABASE_PATH", str(ROOT / "menuflow.db"))); DB.parent.mkdir(parents=True, exist_ok=True)
SECRET = os.getenv("SECRET_KEY") or secrets.token_urlsafe(48)

CODE_TTL = timedelta(minutes=15)       # validade do código de confirmação
CODE_MAX_ATTEMPTS = 5                  # tentativas erradas antes de exigir novo código
CODE_COOLDOWN = 60                     # segundos entre envios de código para o mesmo e-mail
UNVERIFIED_TTL = timedelta(hours=24)   # cadastros sem confirmação de e-mail são descartados
ST_UNVERIFIED, ST_PENDING, ST_APPROVED, ST_SUSPENDED, ST_REJECTED = "Aguardando e-mail", "Pendente", "Aprovado", "Suspenso", "Rejeitado"
# Transições permitidas pelo administrador geral. "Aguardando e-mail" não pode ser aprovado.
TRANSITIONS = {ST_PENDING: {ST_APPROVED, ST_REJECTED}, ST_APPROVED: {ST_SUSPENDED},
               ST_SUSPENDED: {ST_APPROVED}, ST_REJECTED: {ST_PENDING, ST_APPROVED}}
EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
UFS = set("AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO".split())

app = FastAPI(title="MenuFlow API", version="2.1.0")
# O front-end é servido pelo próprio app (mesma origem), então CORS só é ativado se configurado.
_origins = [o.strip() for o in os.getenv("ALLOWED_ORIGINS", "").split(",") if o.strip()]
if _origins:
    app.add_middleware(CORSMiddleware, allow_origins=_origins, allow_methods=["*"], allow_headers=["*"])


@app.exception_handler(RequestValidationError)
async def validation_handler(request, exc):
    """Erros de validação do Pydantic em português e por campo (antes apareciam como [object Object])."""
    fields = {}
    for e in exc.errors():
        name = str(e["loc"][-1]) if e.get("loc") else "body"
        t = e.get("type", "")
        if t == "missing":
            msg = "Campo obrigatório."
        elif t == "string_too_short":
            msg = f"Mínimo de {e.get('ctx', {}).get('min_length', '?')} caracteres."
        elif t == "string_too_long":
            msg = f"Máximo de {e.get('ctx', {}).get('max_length', '?')} caracteres."
        else:
            msg = "Valor inválido."
        fields[name] = msg
    return JSONResponse(status_code=422, content={"detail": {"message": "Confira os campos informados.", "fields": fields}})


@contextmanager
def conn():
    c = sqlite3.connect(DB, timeout=10); c.row_factory = sqlite3.Row; c.execute("PRAGMA foreign_keys=ON")
    try:
        yield c; c.commit()
    except Exception:
        c.rollback(); raise
    finally:
        c.close()

def utcnow(): return datetime.now(timezone.utc).replace(tzinfo=None)
def now(): return utcnow().isoformat(timespec="seconds")

def pw_hash(p):
    s = secrets.token_hex(16); return s + ":" + hashlib.pbkdf2_hmac("sha256", p.encode(), bytes.fromhex(s), 240000).hex()
def pw_ok(p, h):
    try:
        s, d = h.split(":"); return hmac.compare_digest(hashlib.pbkdf2_hmac("sha256", p.encode(), bytes.fromhex(s), 240000).hex(), d)
    except Exception: return False
def make_token(d):
    b = base64.urlsafe_b64encode(json.dumps({**d, "exp": int(time.time()) + 12 * 3600}).encode()).decode().rstrip("=")
    return b + "." + hmac.new(SECRET.encode(), b.encode(), hashlib.sha256).hexdigest()
def read_token(t):
    try:
        b, s = t.split("."); assert hmac.compare_digest(s, hmac.new(SECRET.encode(), b.encode(), hashlib.sha256).hexdigest())
        d = json.loads(base64.urlsafe_b64decode(b + "=" * ((4 - len(b) % 4) % 4))); assert d["exp"] > int(time.time()); return d
    except Exception: raise HTTPException(401, "Sessão inválida ou expirada. Entre novamente.")
def auth(authorization: Optional[str] = Header(None)):
    if not authorization or not authorization.startswith("Bearer "): raise HTTPException(401, "Faça login.")
    u = read_token(authorization[7:])
    if u["role"] == "platform": return u
    with conn() as c:
        r = c.execute("SELECT status FROM restaurants WHERE id=?", (u["rid"],)).fetchone()
        user = c.execute("SELECT active FROM users WHERE id=? AND restaurant_id=?", (u["uid"], u["rid"])).fetchone()
    if not r or r["status"] != ST_APPROVED: raise HTTPException(403, "Restaurante pendente ou suspenso.")
    if not user or not user["active"]: raise HTTPException(401, "Usuário desativado.")
    return u
def rid(u):
    if u["role"] != "restaurant": raise HTTPException(403, "Acesso não permitido.")
    return u["rid"]
def rows(q, p=()):
    with conn() as c: return [dict(x) for x in c.execute(q, p).fetchall()]
def add(t, fields, vals):
    with conn() as c:
        cur = c.execute(f"INSERT INTO {t}({','.join(fields)}) VALUES({','.join('?' for _ in vals)})", vals); return cur.lastrowid

def ensure_columns(c, table, cols):
    have = {x["name"] for x in c.execute(f"PRAGMA table_info({table})")}
    for name, ddl in cols.items():
        if name not in have: c.execute(f"ALTER TABLE {table} ADD COLUMN {name} {ddl}")

def init():
    with conn() as c:
        c.executescript("""
        CREATE TABLE IF NOT EXISTS restaurants(id INTEGER PRIMARY KEY,name TEXT NOT NULL,owner TEXT NOT NULL,email TEXT UNIQUE NOT NULL,phone TEXT DEFAULT '',address TEXT DEFAULT '',status TEXT NOT NULL DEFAULT 'Pendente',created_at TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,name TEXT,email TEXT UNIQUE NOT NULL,password_hash TEXT NOT NULL,active INTEGER DEFAULT 1,FOREIGN KEY(restaurant_id) REFERENCES restaurants(id));
        CREATE TABLE IF NOT EXISTS email_codes(id INTEGER PRIMARY KEY,email TEXT NOT NULL,code_hash TEXT NOT NULL,expires_at TEXT NOT NULL,attempts INTEGER NOT NULL DEFAULT 0,created_at TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS products(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,name TEXT,category TEXT DEFAULT 'Geral',price REAL DEFAULT 0,description TEXT DEFAULT '',ingredients TEXT DEFAULT '',prep_minutes INTEGER DEFAULT 0,available INTEGER DEFAULT 1);
        CREATE TABLE IF NOT EXISTS stock(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,name TEXT,category TEXT DEFAULT 'Geral',quantity REAL DEFAULT 0,minimum REAL DEFAULT 0,expiry TEXT DEFAULT '');
        CREATE TABLE IF NOT EXISTS stock_movements(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,stock_id INTEGER,kind TEXT,quantity REAL,note TEXT DEFAULT '',created_at TEXT);
        CREATE TABLE IF NOT EXISTS employees(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,name TEXT,role TEXT,phone TEXT DEFAULT '',shift TEXT DEFAULT '',hire_date TEXT DEFAULT '',status TEXT DEFAULT 'Ativo');
        CREATE TABLE IF NOT EXISTS orders(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,customer TEXT,items TEXT,total REAL,status TEXT,prep_minutes INTEGER,created_at TEXT);
        CREATE TABLE IF NOT EXISTS payments(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,order_id INTEGER,customer TEXT,amount REAL,method TEXT,status TEXT,created_at TEXT);
        CREATE TABLE IF NOT EXISTS expenses(id INTEGER PRIMARY KEY,restaurant_id INTEGER NOT NULL,description TEXT,amount REAL,created_at TEXT);
        """)
        # Migração: novos campos do estabelecimento. Restaurantes que já existiam ficam com email_verified=1.
        ensure_columns(c, "restaurants", {
            "cnpj": "TEXT", "owner_cpf": "TEXT", "cep": "TEXT", "street": "TEXT", "number": "TEXT",
            "complement": "TEXT", "district": "TEXT", "city": "TEXT", "state": "TEXT",
            "email_verified": "INTEGER NOT NULL DEFAULT 1", "reviewed_at": "TEXT", "review_note": "TEXT"})
        # Índices únicos: bloqueiam CNPJ/CPF duplicados mesmo se o código da aplicação falhar (NULL pode repetir).
        c.execute("CREATE UNIQUE INDEX IF NOT EXISTS ux_restaurants_cnpj ON restaurants(cnpj)")
        c.execute("CREATE UNIQUE INDEX IF NOT EXISTS ux_restaurants_cpf ON restaurants(owner_cpf)")
        tables = ["products", "stock", "stock_movements", "employees", "orders", "payments", "expenses"]
        for t in tables: ensure_columns(c, t, {"restaurant_id": "INTEGER"})
        # Registros antigos (sem restaurant_id) vão para UM restaurante legado específico,
        # nunca para um restaurante real que tenha se cadastrado depois.
        if any(c.execute(f"SELECT COUNT(*) FROM {t} WHERE restaurant_id IS NULL").fetchone()[0] for t in tables):
            r = c.execute("SELECT id FROM restaurants WHERE email='legado@local.invalid'").fetchone()
            if not r:
                c.execute("INSERT INTO restaurants(name,owner,email,status,created_at) VALUES('Restaurante legado','Administrador','legado@local.invalid','Aprovado',?)", (now(),))
                r = c.execute("SELECT id FROM restaurants WHERE email='legado@local.invalid'").fetchone()
            for t in tables: c.execute(f"UPDATE {t} SET restaurant_id=? WHERE restaurant_id IS NULL", (r["id"],))
init()

class Signup(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    cnpj: str = Field(min_length=1, max_length=30)
    owner: str = Field(min_length=2, max_length=120)
    cpf: str = Field(min_length=1, max_length=20)
    email: str = Field(min_length=3, max_length=254)
    password: str = Field(min_length=8, max_length=128)
    phone: str = Field("", max_length=30)
    cep: str = Field(min_length=1, max_length=12)
    street: str = Field(min_length=2, max_length=160)
    number: str = Field(min_length=1, max_length=20)
    complement: str = Field("", max_length=80)
    district: str = Field("", max_length=80)
    city: str = Field(min_length=2, max_length=80)
    state: str = Field(min_length=2, max_length=2)
class VerifyIn(BaseModel): email: str; code: str = Field(min_length=1, max_length=12)
class ResendIn(BaseModel): email: str
class ForgotIn(BaseModel): email: str
class ResetIn(BaseModel):
    email: str; code: str = Field(min_length=1, max_length=12); password: str = Field(min_length=8, max_length=128)
class StatusIn(BaseModel):
    status: Literal["Pendente", "Aprovado", "Suspenso", "Rejeitado"]
    note: str = Field("", max_length=500)
class Login(BaseModel): username: str; password: str

# ───────────────────────── e-mail / código de confirmação ─────────────────────────
def code_hash(email, code): return hmac.new(SECRET.encode(), f"{email}:{code}".encode(), hashlib.sha256).hexdigest()

def check_cooldown(c, email):
    """Impede disparar vários e-mails em sequência para o mesmo endereço."""
    last = c.execute("SELECT created_at FROM email_codes WHERE email=? ORDER BY id DESC LIMIT 1", (email,)).fetchone()
    if last:
        wait = CODE_COOLDOWN - (utcnow() - datetime.fromisoformat(last["created_at"])).total_seconds()
        if wait > 0: raise HTTPException(429, f"Aguarde {int(wait) + 1}s para pedir um novo código.")

def issue_code(c, email):
    """Gera um código de 6 dígitos (guarda só o hash)."""
    check_cooldown(c, email)
    code = f"{secrets.randbelow(10 ** 6):06d}"
    c.execute("DELETE FROM email_codes WHERE email=?", (email,))
    c.execute("INSERT INTO email_codes(email,code_hash,expires_at,attempts,created_at) VALUES(?,?,?,0,?)",
              (email, code_hash(email, code), (utcnow() + CODE_TTL).isoformat(timespec="seconds"), now()))
    return code

def send_code(email, code):
    mailer.send_email(email, "Seu código de confirmação MenuFlow",
        f"Seu código de confirmação é: {code}\n\nEle vale por {int(CODE_TTL.total_seconds() // 60)} minutos. "
        "Se você não pediu este cadastro, ignore esta mensagem.")

def safe_send(to, subject, text):
    """Envio em segundo plano: uma falha de e-mail nunca derruba a requisição."""
    try: mailer.send_email(to, subject, text)
    except Exception as ex: print(f"[MenuFlow] falha ao enviar e-mail para {to}: {ex}", flush=True)

def dev_code_field(code):
    # Só para testes locais: EXPOSE_DEV_CODE=1 E nenhum provedor de e-mail configurado.
    return {"dev_code": code} if os.getenv("EXPOSE_DEV_CODE") == "1" and mailer.provider() == "console" else {}

def fail(status, message, fields=None, code=None):
    d = {"message": message}
    if fields: d["fields"] = fields
    if code: d["code"] = code
    raise HTTPException(status, d)

# ───────────────────────── cadastro de estabelecimento ─────────────────────────
@app.get("/api/health")
def health(): return {"status": "ok", "multi_tenant": True, "email_provider": mailer.provider()}

@app.post("/api/register")
def register(p: Signup, bg: BackgroundTasks):
    email = p.email.strip().lower(); cnpj = clean_cnpj(p.cnpj); cpf = only_digits(p.cpf); uf = p.state.strip().upper()
    errs = {}
    if not EMAIL_RE.match(email): errs["email"] = "E-mail inválido."
    if not valid_cnpj(cnpj): errs["cnpj"] = "CNPJ inválido."
    if not valid_cpf(cpf): errs["cpf"] = "CPF inválido."
    if not valid_cep_format(p.cep): errs["cep"] = "CEP inválido."
    if uf not in UFS: errs["state"] = "UF inválida."
    if "cep" not in errs and lookup_cep(p.cep) == {}: errs["cep"] = "CEP não encontrado."  # serviço fora do ar não bloqueia
    if errs: fail(422, "Confira os campos destacados.", errs)

    admin_email = os.getenv("PLATFORM_ADMIN_EMAIL", "").strip().lower()
    address = f"{p.street.strip()}, {p.number.strip()}" + (f" - {p.complement.strip()}" if p.complement.strip() else "") \
        + (f" - {p.district.strip()}" if p.district.strip() else "") + f" - {p.city.strip()}/{uf} - CEP {fmt_cep(p.cep)}"
    try:
        with conn() as c:
            # descarta cadastros antigos que nunca confirmaram o e-mail
            old = [x["id"] for x in c.execute("SELECT id FROM restaurants WHERE email_verified=0 AND created_at<?", ((utcnow() - UNVERIFIED_TTL).isoformat(timespec="seconds"),))]
            dups, stale = {}, list(old)
            for r in c.execute("SELECT id,email,cnpj,owner_cpf,email_verified FROM restaurants WHERE lower(email)=? OR cnpj=? OR owner_cpf=?", (email, cnpj, cpf)):
                if r["email_verified"]:
                    if (r["email"] or "").lower() == email: dups["email"] = "Este e-mail já está cadastrado."
                    if r["cnpj"] == cnpj: dups["cnpj"] = "Este CNPJ já está cadastrado."
                    if r["owner_cpf"] == cpf: dups["cpf"] = "Este CPF já está cadastrado."
                else: stale.append(r["id"])  # tentativa anterior sem confirmação: é substituída
            if email == admin_email: dups["email"] = "Este e-mail já está cadastrado."
            if dups: fail(409, "Já existe um cadastro com estes dados.", dups)
            for sid in set(stale):
                c.execute("DELETE FROM email_codes WHERE email=(SELECT email FROM restaurants WHERE id=?)", (sid,))
                c.execute("DELETE FROM users WHERE restaurant_id=?", (sid,))
                c.execute("DELETE FROM restaurants WHERE id=?", (sid,))
            cur = c.execute("INSERT INTO restaurants(name,owner,email,phone,address,status,created_at,cnpj,owner_cpf,cep,street,number,complement,district,city,state,email_verified) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,1)",
                (p.name.strip(), p.owner.strip(), email, p.phone.strip(), address, ST_PENDING, now(), cnpj, cpf, only_digits(p.cep),
                 p.street.strip(), p.number.strip(), p.complement.strip(), p.district.strip(), p.city.strip(), uf))
            c.execute("INSERT INTO users(restaurant_id,name,email,password_hash) VALUES(?,?,?,?)", (cur.lastrowid, p.owner.strip(), email, pw_hash(p.password)))
    except sqlite3.IntegrityError:
        fail(409, "Já existe um cadastro com estes dados.")
    if admin_email:
        bg.add_task(safe_send, admin_email, "Novo estabelecimento aguardando aprovação",
                    f"{p.name.strip()} (responsável: {p.owner.strip()}) se cadastrou e aguarda sua aprovação no painel do MenuFlow.")
    return {"ok": True, "email": email, "message": "Cadastro enviado! Você receberá um e-mail quando o MenuFlow aprovar."}

@app.post("/api/register/verify")
def register_verify(p: VerifyIn, bg: BackgroundTasks):
    email = p.email.strip().lower(); code = re.sub(r"\D", "", p.code); error = None; info = None
    with conn() as c:
        r = c.execute("SELECT id,name,owner,email_verified FROM restaurants WHERE lower(email)=?", (email,)).fetchone()
        row = c.execute("SELECT * FROM email_codes WHERE email=? ORDER BY id DESC LIMIT 1", (email,)).fetchone()
        if not r: error = (404, "Cadastro não encontrado. Faça o cadastro novamente.")
        elif r["email_verified"]: return {"ok": True, "message": "E-mail já confirmado. Aguarde a aprovação do MenuFlow."}
        elif not row: error = (400, "Nenhum código ativo. Peça um novo código.")
        elif datetime.fromisoformat(row["expires_at"]) < utcnow(): error = (400, "Código expirado. Peça um novo código.")
        elif row["attempts"] >= CODE_MAX_ATTEMPTS: error = (429, "Muitas tentativas erradas. Peça um novo código.")
        elif not hmac.compare_digest(row["code_hash"], code_hash(email, code)):
            c.execute("UPDATE email_codes SET attempts=attempts+1 WHERE id=?", (row["id"],))
            left = CODE_MAX_ATTEMPTS - row["attempts"] - 1
            error = (400, f"Código incorreto. {left} tentativa(s) restante(s)." if left > 0 else "Código incorreto. Peça um novo código.")
        else:
            c.execute("UPDATE restaurants SET email_verified=1,status=? WHERE id=?", (ST_PENDING, r["id"]))
            c.execute("DELETE FROM email_codes WHERE email=?", (email,))
            info = dict(r)
    if error: fail(*error)   # fora do "with": o contador de tentativas é gravado mesmo quando o código está errado
    admin = os.getenv("PLATFORM_ADMIN_EMAIL", "").strip()
    if admin:
        bg.add_task(safe_send, admin, "Novo estabelecimento aguardando aprovação",
                    f"{info['name']} (responsável: {info['owner']}) confirmou o e-mail e aguarda sua aprovação no painel do MenuFlow.")
    return {"ok": True, "message": "E-mail confirmado! Seu cadastro foi enviado para aprovação do MenuFlow."}

@app.post("/api/register/resend")
def register_resend(p: ResendIn):
    email = p.email.strip().lower(); code = None
    with conn() as c:
        r = c.execute("SELECT email_verified FROM restaurants WHERE lower(email)=?", (email,)).fetchone()
        if r and not r["email_verified"]: code = issue_code(c, email)
    if code:
        try: send_code(email, code)
        except Exception as ex: print(f"[MenuFlow] falha ao reenviar código para {email}: {ex}", flush=True); fail(502, "Não foi possível enviar o e-mail agora. Tente novamente em instantes.")
    return {"ok": True, "message": "Se existir um cadastro aguardando confirmação, enviamos um novo código.", **(dev_code_field(code) if code else {})}

# ───────────────────────── recuperação de senha (usada pelo app Flutter) ─────────────────────────
def reset_key(email): return "reset:" + email   # chave separada na tabela email_codes (não mistura com a confirmação de cadastro)

@app.post("/api/password/forgot")
def password_forgot(p: ForgotIn):
    email = p.email.strip().lower(); code = None
    with conn() as c:
        if c.execute("SELECT 1 FROM users WHERE lower(email)=?", (email,)).fetchone():
            code = issue_code(c, reset_key(email))
    if code:
        try:
            mailer.send_email(email, "Recuperação de senha MenuFlow",
                f"Seu código para redefinir a senha é: {code}\n\nEle vale por {int(CODE_TTL.total_seconds() // 60)} minutos. "
                "Se não foi você, ignore esta mensagem.")
        except Exception as ex:
            print(f"[MenuFlow] falha ao enviar código de recuperação para {email}: {ex}", flush=True)
            fail(502, "Não foi possível enviar o e-mail agora. Tente novamente em instantes.")
    return {"ok": True, "message": "Se o e-mail estiver cadastrado, enviamos um código para redefinir a senha.", **(dev_code_field(code) if code else {})}

@app.post("/api/password/reset")
def password_reset(p: ResetIn):
    email = p.email.strip().lower(); code = re.sub(r"\D", "", p.code); key = reset_key(email); error = None
    with conn() as c:
        row = c.execute("SELECT * FROM email_codes WHERE email=? ORDER BY id DESC LIMIT 1", (key,)).fetchone()
        if not row: error = (400, "Nenhum código ativo. Peça um novo código.")
        elif datetime.fromisoformat(row["expires_at"]) < utcnow(): error = (400, "Código expirado. Peça um novo código.")
        elif row["attempts"] >= CODE_MAX_ATTEMPTS: error = (429, "Muitas tentativas erradas. Peça um novo código.")
        elif not hmac.compare_digest(row["code_hash"], code_hash(key, code)):
            c.execute("UPDATE email_codes SET attempts=attempts+1 WHERE id=?", (row["id"],))
            left = CODE_MAX_ATTEMPTS - row["attempts"] - 1
            error = (400, f"Código incorreto. {left} tentativa(s) restante(s)." if left > 0 else "Código incorreto. Peça um novo código.")
        else:
            c.execute("UPDATE users SET password_hash=? WHERE lower(email)=?", (pw_hash(p.password), email))
            c.execute("DELETE FROM email_codes WHERE email=?", (key,))
    if error: fail(*error)
    return {"ok": True, "message": "Senha redefinida! Entre com a nova senha."}

# ───────────────────────── login ─────────────────────────
@app.post("/api/login")
def login(p: Login):
    email = p.username.strip().lower(); pe = os.getenv("PLATFORM_ADMIN_EMAIL", "").lower(); pp = os.getenv("PLATFORM_ADMIN_PASSWORD", "")
    if pe and pp and hmac.compare_digest(email.encode(), pe.encode()) and hmac.compare_digest(p.password.encode(), pp.encode()):  # .encode(): str não-ASCII faria compare_digest lançar TypeError (500)
        return {"ok": True, "role": "platform", "token": make_token({"role": "platform", "user": "Administrador MenuFlow"})}
    with conn() as c:
        u = c.execute("SELECT u.*,r.name restaurant,r.status,r.review_note FROM users u JOIN restaurants r ON r.id=u.restaurant_id WHERE lower(u.email)=?", (email,)).fetchone()
    if not u or not pw_ok(p.password, u["password_hash"]): raise HTTPException(401, "E-mail ou senha inválidos.")
    if not u["active"]: raise HTTPException(403, "Usuário desativado.")
    s = u["status"]
    if s == ST_UNVERIFIED: fail(403, "Confirme seu e-mail para continuar o cadastro.", code="EMAIL_NOT_VERIFIED")
    if s == ST_PENDING: raise HTTPException(403, "Seu cadastro está em análise pelo MenuFlow. Avisaremos por e-mail.")
    if s == ST_REJECTED: raise HTTPException(403, "Cadastro não aprovado." + (f" Motivo: {u['review_note']}" if u["review_note"] else ""))
    if s == ST_SUSPENDED: raise HTTPException(403, "Restaurante suspenso. Entre em contato com o suporte do MenuFlow.")
    return {"ok": True, "role": "admin", "user": u["name"], "restaurant": u["restaurant"],
            "token": make_token({"role": "restaurant", "uid": u["id"], "rid": u["restaurant_id"], "user": u["name"], "restaurant": u["restaurant"]})}

# ───────────────────────── administrador geral: aprovação ─────────────────────────
def platform_only(u):
    if u["role"] != "platform": raise HTTPException(403, "Acesso restrito.")

@app.get("/api/platform/restaurants")
def platform_restaurants(u=Depends(auth)):
    platform_only(u)
    out = []
    for r in rows("SELECT id,name,owner,email,phone,address,status,created_at,cnpj,owner_cpf,cep,street,number,district,city,state,email_verified,reviewed_at,review_note FROM restaurants ORDER BY id DESC"):
        r["cpf_masked"] = mask_cpf(r.pop("owner_cpf") or "")  # o admin não precisa ver o CPF completo
        r["cnpj"] = fmt_cnpj(r["cnpj"] or ""); r["cep"] = fmt_cep(r["cep"] or ""); out.append(r)
    return out

NOTICE = {ST_APPROVED: ("Seu cadastro no MenuFlow foi aprovado", "Seu estabelecimento {n} foi aprovado. Já é possível entrar no sistema com seu e-mail e senha."),
          ST_REJECTED: ("Seu cadastro no MenuFlow não foi aprovado", "O cadastro de {n} não foi aprovado.{m}"),
          ST_SUSPENDED: ("Seu acesso ao MenuFlow foi suspenso", "O acesso de {n} foi suspenso.{m} Entre em contato com o suporte.")}

@app.patch("/api/platform/restaurants/{i}")
def platform_status(i: int, p: StatusIn, bg: BackgroundTasks, u=Depends(auth)):
    platform_only(u); note = p.note.strip()
    with conn() as c:
        r = c.execute("SELECT name,email,status FROM restaurants WHERE id=?", (i,)).fetchone()
        if not r: raise HTTPException(404, "Restaurante não encontrado.")
        if p.status not in TRANSITIONS.get(r["status"], set()):
            hint = " O e-mail ainda não foi confirmado." if r["status"] == ST_UNVERIFIED else ""
            raise HTTPException(409, f"Não é possível mudar de “{r['status']}” para “{p.status}”.{hint}")
        if p.status == ST_REJECTED and len(note) < 3: raise HTTPException(400, "Informe o motivo da rejeição.")
        c.execute("UPDATE restaurants SET status=?,reviewed_at=?,review_note=? WHERE id=?", (p.status, now(), note, i))
    if p.status in NOTICE:
        subj, body = NOTICE[p.status]
        bg.add_task(safe_send, r["email"], subj, body.format(n=r["name"], m=f" Motivo: {note}." if note else ""))
    return {"ok": True, "status": p.status}

# ───────────────────────── modelos operacionais e rotas por restaurante ─────────────────────────
class Product(BaseModel):name:str;category:str="Geral";price:float=0;description:str="";ingredients:str="";prep_minutes:int=0;available:bool=True
class Stock(BaseModel):name:str;category:str="Geral";quantity:float=0;minimum:float=0;expiry:str=""
class Employee(BaseModel):name:str;role:str="Atendente";phone:str="";shift:str="Integral";hire_date:str="";status:str="Ativo"
class Order(BaseModel):customer:str="Cliente balcão";items:str="Pedido";total:float=0;status:str="Aguardando";prep_minutes:int=15
class Payment(BaseModel):order_id:Optional[int]=None;customer:str="Cliente balcão";amount:float=0;method:str="PIX";status:str="Pago"

@app.get("/api/restaurant")
def my_restaurant(u=Depends(auth)):
    r = rid(u)
    return rows("SELECT name,address,cep,street,number,district,city,state,phone FROM restaurants WHERE id=?", (r,))[0]

@app.get("/api/dashboard")
def dashboard(u=Depends(auth)):
 r=rid(u)
 with conn() as c:
  sales=c.execute("SELECT COALESCE(SUM(amount),0) FROM payments WHERE restaurant_id=? AND status='Pago'",(r,)).fetchone()[0]
  orders=c.execute("SELECT COUNT(*) FROM orders WHERE restaurant_id=? AND status!='Concluído'",(r,)).fetchone()[0]
  low=c.execute("SELECT COUNT(*) FROM stock WHERE restaurant_id=? AND quantity<minimum",(r,)).fetchone()[0]
  team=c.execute("SELECT COUNT(*) FROM employees WHERE restaurant_id=? AND status='Ativo'",(r,)).fetchone()[0]
 return {"sales":sales,"open_orders":orders,"low_stock":low,"active_employees":team}
@app.get("/api/products")
def get_products(u=Depends(auth)):return rows("SELECT * FROM products WHERE restaurant_id=? ORDER BY id DESC",(rid(u),))
@app.post("/api/products")
def post_product(p:Product,u=Depends(auth)):
 r=rid(u);i=add("products",["restaurant_id","name","category","price","description","ingredients","prep_minutes","available"],[r,p.name,p.category,p.price,p.description,p.ingredients,p.prep_minutes,int(p.available)]);return rows("SELECT * FROM products WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.put("/api/products/{i}")
def put_product(i:int,p:Product,u=Depends(auth)):
 r=rid(u)
 with conn() as c:x=c.execute("UPDATE products SET name=?,category=?,price=?,description=?,ingredients=?,prep_minutes=?,available=? WHERE id=? AND restaurant_id=?",(p.name,p.category,p.price,p.description,p.ingredients,p.prep_minutes,int(p.available),i,r))
 if not x.rowcount:raise HTTPException(404,"Produto não encontrado neste restaurante.")
 return rows("SELECT * FROM products WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.delete("/api/products/{i}")
def delete_product(i:int,u=Depends(auth)):
 with conn() as c:x=c.execute("DELETE FROM products WHERE id=? AND restaurant_id=?",(i,rid(u)))
 if not x.rowcount:raise HTTPException(404,"Produto não encontrado neste restaurante.")
 return {"ok":True}
@app.get("/api/stock")
def get_stock(u=Depends(auth)):return rows("SELECT *,CASE WHEN quantity<minimum THEN 'Baixo' ELSE 'Normal' END status FROM stock WHERE restaurant_id=? ORDER BY id DESC",(rid(u),))
@app.post("/api/stock")
def post_stock(p:Stock,u=Depends(auth)):
 r=rid(u);i=add("stock",["restaurant_id","name","category","quantity","minimum","expiry"],[r,p.name,p.category,p.quantity,p.minimum,p.expiry]);return rows("SELECT * FROM stock WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.put("/api/stock/{i}")
def put_stock(i:int,p:Stock,u=Depends(auth)):
 r=rid(u)
 with conn() as c:x=c.execute("UPDATE stock SET name=?,category=?,quantity=?,minimum=?,expiry=? WHERE id=? AND restaurant_id=?",(p.name,p.category,p.quantity,p.minimum,p.expiry,i,r))
 if not x.rowcount:raise HTTPException(404,"Item não encontrado neste restaurante.")
 return rows("SELECT * FROM stock WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.get("/api/stock/movements")
def get_moves(u=Depends(auth)):return rows("SELECT m.*,s.name item_name FROM stock_movements m JOIN stock s ON s.id=m.stock_id AND s.restaurant_id=m.restaurant_id WHERE m.restaurant_id=? ORDER BY m.id DESC",(rid(u),))
@app.post("/api/stock/movements")
def post_move(p:dict,u=Depends(auth)):
 r=rid(u);sid=int(p.get("stock_id",0));q=float(p.get("quantity",0));k=p.get("kind")
 if k not in ("Entrada","Saída") or q<=0:raise HTTPException(400,"Movimento inválido.")
 with conn() as c:
  x=c.execute("SELECT quantity FROM stock WHERE id=? AND restaurant_id=?",(sid,r)).fetchone()
  if not x:raise HTTPException(404,"Item não encontrado neste restaurante.")
  n=x["quantity"]+q if k=="Entrada" else x["quantity"]-q
  if n<0:raise HTTPException(400,"Estoque insuficiente.")
  c.execute("UPDATE stock SET quantity=? WHERE id=? AND restaurant_id=?",(n,sid,r))
  c.execute("INSERT INTO stock_movements(restaurant_id,stock_id,kind,quantity,note,created_at) VALUES(?,?,?,?,?,?)",(r,sid,k,q,str(p.get("note","")),now()))
 return {"ok":True,"quantity":n}
@app.get("/api/employees")
def get_emps(u=Depends(auth)):return rows("SELECT * FROM employees WHERE restaurant_id=? ORDER BY id DESC",(rid(u),))
@app.post("/api/employees")
def post_emp(p:Employee,u=Depends(auth)):
 r=rid(u);i=add("employees",["restaurant_id","name","role","phone","shift","hire_date","status"],[r,p.name,p.role,p.phone,p.shift,p.hire_date,p.status]);return rows("SELECT * FROM employees WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.put("/api/employees/{i}")
def put_emp(i:int,p:Employee,u=Depends(auth)):
 r=rid(u)
 with conn() as c:x=c.execute("UPDATE employees SET name=?,role=?,phone=?,shift=?,hire_date=?,status=? WHERE id=? AND restaurant_id=?",(p.name,p.role,p.phone,p.shift,p.hire_date,p.status,i,r))
 if not x.rowcount:raise HTTPException(404,"Funcionário não encontrado.")
 return rows("SELECT * FROM employees WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.get("/api/orders")
def get_orders(u=Depends(auth)):return rows("SELECT * FROM orders WHERE restaurant_id=? ORDER BY id DESC",(rid(u),))
@app.post("/api/orders")
def post_order(p:Order,u=Depends(auth)):
 r=rid(u);i=add("orders",["restaurant_id","customer","items","total","status","prep_minutes","created_at"],[r,p.customer,p.items,p.total,p.status,p.prep_minutes,now()]);return rows("SELECT * FROM orders WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.patch("/api/orders/{i}/status")
def patch_order(i:int,p:dict,u=Depends(auth)):
 r=rid(u);s=p.get("status")
 if s not in ("Aguardando","Em preparo","Concluído"):raise HTTPException(400,"Status inválido.")
 with conn() as c:x=c.execute("UPDATE orders SET status=? WHERE id=? AND restaurant_id=?",(s,i,r))
 if not x.rowcount:raise HTTPException(404,"Pedido não encontrado neste restaurante.")
 return rows("SELECT * FROM orders WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.get("/api/payments")
def get_payments(u=Depends(auth)):return rows("SELECT * FROM payments WHERE restaurant_id=? ORDER BY id DESC",(rid(u),))
@app.post("/api/payments")
def post_payment(p:Payment,u=Depends(auth)):
 r=rid(u)
 if p.order_id and not rows("SELECT id FROM orders WHERE id=? AND restaurant_id=?",(p.order_id,r)):raise HTTPException(404,"Pedido não encontrado neste restaurante.")
 i=add("payments",["restaurant_id","order_id","customer","amount","method","status","created_at"],[r,p.order_id,p.customer,p.amount,p.method,p.status,now()]);return rows("SELECT * FROM payments WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.post("/api/expenses")
def post_expense(p:dict,u=Depends(auth)):
 r=rid(u);i=add("expenses",["restaurant_id","description","amount","created_at"],[r,str(p.get("description","Despesa")),float(p.get("amount",0)),now()]);return rows("SELECT * FROM expenses WHERE id=? AND restaurant_id=?",(i,r))[0]
@app.get("/api/reports")
def reports(u=Depends(auth)):
 r=rid(u)
 with conn() as c:
  s=c.execute("SELECT COALESCE(SUM(amount),0) FROM payments WHERE restaurant_id=? AND status='Pago'",(r,)).fetchone()[0]
  e=c.execute("SELECT COALESCE(SUM(amount),0) FROM expenses WHERE restaurant_id=?",(r,)).fetchone()[0]
  n=c.execute("SELECT COUNT(*) FROM payments WHERE restaurant_id=? AND status='Pago'",(r,)).fetchone()[0]
  m=[dict(x) for x in c.execute("SELECT method,SUM(amount) total FROM payments WHERE restaurant_id=? AND status='Pago' GROUP BY method",(r,))]
  cats=[dict(x) for x in c.execute("SELECT category,SUM(price) total FROM products WHERE restaurant_id=? GROUP BY category",(r,))]
 return {"sales":s,"expenses":e,"result":s-e,"payments_count":n,"average_ticket":s/n if n else 0,"by_method":m,"by_category":cats}
app.mount("/",StaticFiles(directory=ROOT/"frontend",html=True),name="frontend")
