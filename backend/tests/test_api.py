"""Testes de integração. Rodar:  pip install -r requirements-dev.txt && pytest -q"""
import os, sys, tempfile, itertools
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
os.environ.update(DATABASE_PATH=tempfile.mkdtemp() + "/test.db", SECRET_KEY="x" * 40, CEP_LOOKUP="0",
                  PLATFORM_ADMIN_EMAIL="admin@menuflow.test", PLATFORM_ADMIN_PASSWORD="SenhaAdmin#123", EXPOSE_DEV_CODE="1")
for k in ("RESEND_API_KEY", "SMTP_HOST", "MAIL_FROM"): os.environ.pop(k, None)

import pytest
from fastapi.testclient import TestClient
import main
from validators import _cnpj_dv, _W1, _W2

client = TestClient(main.app)
_seq = itertools.count(1)

def make_cpf(n):
    base = f"{n:09d}"
    for k in (9, 10):
        base += str((sum(int(base[i]) * (k + 1 - i) for i in range(k)) * 10) % 11 % 10)
    return base

def make_cnpj(n):
    b = f"{n:08d}0001"; d1 = _cnpj_dv(b, _W1); d2 = _cnpj_dv(b + str(d1), _W2); return f"{b}{d1}{d2}"

def payload(**over):
    n = next(_seq) + 100
    d = dict(name=f"Restaurante {n}", cnpj=make_cnpj(n), owner=f"Dono {n}", cpf=make_cpf(n), email=f"dono{n}@teste.com",
             password="Senha1234", phone="", cep="01310-100", street="Av. Paulista", number="1000", city="São Paulo", state="SP")
    d.update(over); return d

def admin_headers():
    t = client.post("/api/login", json={"username": "admin@menuflow.test", "password": "SenhaAdmin#123"}).json()["token"]
    return {"Authorization": "Bearer " + t}

def signup_verified(**over):
    p = payload(**over); r = client.post("/api/register", json=p); assert r.status_code == 200, r.text
    return p

def approved_restaurant():
    p = signup_verified(); rid = next(x["id"] for x in client.get("/api/platform/restaurants", headers=admin_headers()).json() if x["email"] == p["email"])
    assert client.patch(f"/api/platform/restaurants/{rid}", json={"status": "Aprovado"}, headers=admin_headers()).status_code == 200
    t = client.post("/api/login", json={"username": p["email"], "password": p["password"]}).json()["token"]
    return {"rid": rid, "h": {"Authorization": "Bearer " + t}, **p}

# ─── validação ───
def test_invalid_documents_return_field_errors():
    r = client.post("/api/register", json=payload(cnpj="11.222.333/0001-82", cpf="111.111.111-11", cep="00000-000"))
    assert r.status_code == 422
    f = r.json()["detail"]["fields"]; assert {"cnpj", "cpf", "cep"} <= set(f)

def test_missing_fields_are_readable():
    r = client.post("/api/register", json={"name": "x"}); assert r.status_code == 422
    assert r.json()["detail"]["fields"]["cnpj"] == "Campo obrigatório."

def test_alphanumeric_cnpj_accepted():
    r = client.post("/api/register", json=payload(cnpj="12.ABC.345/01DE-35")); assert r.status_code == 200, r.text

# ─── cadastro sem confirmação de e-mail ───
def test_register_goes_straight_to_pending():
    p = payload(); r = client.post("/api/register", json=p)
    assert r.status_code == 200 and "dev_code" not in r.json()
    l = client.post("/api/login", json={"username": p["email"], "password": p["password"]})
    assert l.status_code == 403 and "análise" in l.json()["detail"]
    rid = next(x["id"] for x in client.get("/api/platform/restaurants", headers=admin_headers()).json() if x["email"] == p["email"])
    assert client.patch(f"/api/platform/restaurants/{rid}", json={"status": "Aprovado"}, headers=admin_headers()).status_code == 200

# ─── duplicidade ───
def test_duplicates_blocked():
    p = signup_verified()
    for field, other in (("email", {"email": p["email"].upper()}), ("cnpj", {"cnpj": p["cnpj"]}), ("cpf", {"cpf": p["cpf"]})):
        r = client.post("/api/register", json=payload(**other)); assert r.status_code == 409, field
        assert field in r.json()["detail"]["fields"]

def test_platform_admin_email_cannot_be_registered():
    assert client.post("/api/register", json=payload(email="admin@menuflow.test")).status_code == 409

# ─── aprovação ───
def test_approval_flow_and_statuses():
    p = signup_verified(); h = admin_headers()
    rid = next(x["id"] for x in client.get("/api/platform/restaurants", headers=h).json() if x["email"] == p["email"])
    row = next(x for x in client.get("/api/platform/restaurants", headers=h).json() if x["id"] == rid)
    assert row["status"] == "Pendente" and row["cpf_masked"].startswith("***") and "cpf" not in row and "owner_cpf" not in row
    assert client.patch(f"/api/platform/restaurants/{rid}", json={"status": "Rejeitado"}, headers=h).status_code == 400  # exige motivo
    assert client.patch(f"/api/platform/restaurants/{rid}", json={"status": "Rejeitado", "note": "Dados incompletos"}, headers=h).status_code == 200
    l = client.post("/api/login", json={"username": p["email"], "password": p["password"]}); assert "Dados incompletos" in l.json()["detail"]
    assert client.patch(f"/api/platform/restaurants/{rid}", json={"status": "Aprovado"}, headers=h).status_code == 200
    tok = client.post("/api/login", json={"username": p["email"], "password": p["password"]}).json()["token"]
    assert client.get("/api/products", headers={"Authorization": "Bearer " + tok}).status_code == 200
    assert client.patch(f"/api/platform/restaurants/{rid}", json={"status": "Suspenso"}, headers=h).status_code == 200
    assert client.get("/api/products", headers={"Authorization": "Bearer " + tok}).status_code == 403  # token antigo deixa de valer

def test_platform_endpoints_restricted():
    a = approved_restaurant()
    assert client.get("/api/platform/restaurants", headers=a["h"]).status_code == 403
    assert client.get("/api/platform/restaurants").status_code == 401
    assert client.get("/api/products", headers=admin_headers()).status_code == 403  # admin geral não usa o painel operacional

# ─── isolamento entre restaurantes ───
def test_tenant_isolation():
    A, B = approved_restaurant(), approved_restaurant()
    prod = client.post("/api/products", json={"name": "Pizza A", "price": 30}, headers=A["h"]).json()
    stock = client.post("/api/stock", json={"name": "Farinha A", "quantity": 10, "minimum": 2}, headers=A["h"]).json()
    emp = client.post("/api/employees", json={"name": "Func A"}, headers=A["h"]).json()
    order = client.post("/api/orders", json={"customer": "Cli A", "items": "Pizza", "total": 30}, headers=A["h"]).json()
    client.post("/api/payments", json={"order_id": order["id"], "amount": 30, "customer": "Cli A"}, headers=A["h"])
    client.post("/api/expenses", json={"description": "Gás A", "amount": 5}, headers=A["h"])
    client.post("/api/stock/movements", json={"stock_id": stock["id"], "kind": "Saída", "quantity": 1}, headers=A["h"])

    for path in ("products", "stock", "employees", "orders", "payments", "stock/movements"):
        assert client.get("/api/" + path, headers=B["h"]).json() == [], path           # B não enxerga nada de A
    assert client.get("/api/dashboard", headers=B["h"]).json() == {"sales": 0, "open_orders": 0, "low_stock": 0, "active_employees": 0}
    rep = client.get("/api/reports", headers=B["h"]).json(); assert rep["sales"] == 0 and rep["expenses"] == 0

    assert client.put(f"/api/products/{prod['id']}", json={"name": "hack"}, headers=B["h"]).status_code == 404
    assert client.delete(f"/api/products/{prod['id']}", headers=B["h"]).status_code == 404
    assert client.put(f"/api/stock/{stock['id']}", json={"name": "hack"}, headers=B["h"]).status_code == 404
    assert client.put(f"/api/employees/{emp['id']}", json={"name": "hack"}, headers=B["h"]).status_code == 404
    assert client.patch(f"/api/orders/{order['id']}/status", json={"status": "Concluído"}, headers=B["h"]).status_code == 404
    assert client.post("/api/stock/movements", json={"stock_id": stock["id"], "kind": "Entrada", "quantity": 5}, headers=B["h"]).status_code == 404
    assert client.post("/api/payments", json={"order_id": order["id"], "amount": 1, "customer": "x"}, headers=B["h"]).status_code == 404

    # A continua intacto
    assert client.get("/api/products", headers=A["h"]).json()[0]["name"] == "Pizza A"
    assert client.get("/api/orders", headers=A["h"]).json()[0]["status"] == "Aguardando"
    assert client.get("/api/stock", headers=A["h"]).json()[0]["quantity"] == 9

def test_forged_token_rejected():
    a = approved_restaurant(); tok = a["h"]["Authorization"][7:]
    body, sig = tok.split("."); assert client.get("/api/products", headers={"Authorization": f"Bearer {body}.{'0' * 64}"}).status_code == 401


# ─── recuperação de senha e dados do restaurante (usados pelo app Flutter) ───
def test_password_recovery_flow():
    r = approved_restaurant()
    f = client.post("/api/password/forgot", json={"email": r["email"]}); assert f.status_code == 200
    code = f.json()["dev_code"]
    bad = client.post("/api/password/reset", json={"email": r["email"], "code": "000000" if code != "000000" else "111111", "password": "NovaSenha123"})
    assert bad.status_code == 400
    ok = client.post("/api/password/reset", json={"email": r["email"], "code": code, "password": "NovaSenha123"}); assert ok.status_code == 200, ok.text
    assert client.post("/api/login", json={"username": r["email"], "password": r["password"]}).status_code == 401   # senha antiga não vale mais
    assert client.post("/api/login", json={"username": r["email"], "password": "NovaSenha123"}).status_code == 200

def test_password_forgot_unknown_email_does_not_reveal():
    r = client.post("/api/password/forgot", json={"email": "ninguem@teste.com"})
    assert r.status_code == 200 and "dev_code" not in r.json()

def test_my_restaurant_returns_only_own_data():
    r = approved_restaurant()
    d = client.get("/api/restaurant", headers=r["h"]).json()
    assert d["name"] == r["name"] and d["city"] == "São Paulo"
    assert client.get("/api/restaurant", headers=admin_headers()).status_code == 403   # admin geral não tem restaurante
