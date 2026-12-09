"""Validações de documentos brasileiros (CPF, CNPJ numérico e alfanumérico, CEP)."""
import json
import os
import re
import urllib.request


def only_digits(value: str) -> str:
    return re.sub(r"\D", "", value or "")


def clean_cnpj(value: str) -> str:
    """Remove máscara e põe em maiúsculas (o CNPJ pode ter letras desde jul/2026)."""
    return re.sub(r"[^0-9A-Za-z]", "", value or "").upper()


def valid_cpf(value: str) -> bool:
    d = only_digits(value)
    if len(d) != 11 or d == d[0] * 11:
        return False
    for n in (9, 10):
        total = sum(int(d[i]) * (n + 1 - i) for i in range(n))
        if (total * 10) % 11 % 10 != int(d[n]):
            return False
    return True


_W1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
_W2 = [6] + _W1


def _cnpj_dv(chars: str, weights) -> int:
    # Regra da Receita: valor = código ASCII - 48 (0-9 valem 0-9; A=17 ... Z=42), módulo 11.
    total = sum((ord(c) - 48) * w for c, w in zip(chars, weights))
    r = total % 11
    return 0 if r < 2 else 11 - r


def valid_cnpj(value: str) -> bool:
    c = clean_cnpj(value)
    if not re.fullmatch(r"[0-9A-Z]{12}[0-9]{2}", c) or c == c[0] * 14:
        return False
    d1 = _cnpj_dv(c[:12], _W1)
    d2 = _cnpj_dv(c[:12] + str(d1), _W2)
    return c[12:] == f"{d1}{d2}"


def valid_cep_format(value: str) -> bool:
    d = only_digits(value)
    return len(d) == 8 and d != "00000000"


def lookup_cep(value: str, timeout: float = 3.0):
    """Consulta o ViaCEP. Retorna dict com o endereço, {} se o CEP não existe,
    ou None se o serviço estiver indisponível (nesse caso o cadastro não é bloqueado)."""
    if os.getenv("CEP_LOOKUP", "1") == "0":
        return None
    try:
        req = urllib.request.Request(
            f"https://viacep.com.br/ws/{only_digits(value)}/json/",
            headers={"User-Agent": "MenuFlow/2.1"},
        )
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = json.loads(r.read().decode("utf-8"))
        return {} if data.get("erro") else data
    except Exception:
        return None


def mask_cpf(value: str) -> str:
    d = only_digits(value)
    return f"***.{d[3:6]}.{d[6:9]}-**" if len(d) == 11 else ""


def fmt_cnpj(value: str) -> str:
    c = clean_cnpj(value)
    return f"{c[:2]}.{c[2:5]}.{c[5:8]}/{c[8:12]}-{c[12:]}" if len(c) == 14 else c


def fmt_cep(value: str) -> str:
    d = only_digits(value)
    return f"{d[:5]}-{d[5:]}" if len(d) == 8 else d
