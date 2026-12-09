"""Envio de e-mails transacionais.

Provedores (use UM deles, via variáveis de ambiente):
  1) Resend (API HTTPS, recomendado no Render):  RESEND_API_KEY + MAIL_FROM
  2) SMTP:  SMTP_HOST, SMTP_PORT (587), SMTP_USER, SMTP_PASSWORD, MAIL_FROM
Sem nenhum provedor, o e-mail é apenas escrito no log do servidor (modo desenvolvimento).
"""
import json
import os
import smtplib
import urllib.request
from email.message import EmailMessage


def provider() -> str:
    if os.getenv("RESEND_API_KEY") and os.getenv("MAIL_FROM"):
        return "resend"
    if os.getenv("SMTP_HOST") and os.getenv("MAIL_FROM"):
        return "smtp"
    return "console"


def send_email(to: str, subject: str, text: str) -> str:
    """Envia o e-mail e devolve o provedor usado. Lança exceção se o envio falhar."""
    p = provider()
    sender = os.getenv("MAIL_FROM", "MenuFlow <no-reply@localhost>")
    if p == "resend":
        req = urllib.request.Request(
            "https://api.resend.com/emails",
            data=json.dumps({"from": sender, "to": [to], "subject": subject, "text": text}).encode(),
            headers={"Authorization": "Bearer " + os.environ["RESEND_API_KEY"], "Content-Type": "application/json"},
            method="POST",
        )
        urllib.request.urlopen(req, timeout=10).read()
    elif p == "smtp":
        msg = EmailMessage()
        msg["From"], msg["To"], msg["Subject"] = sender, to, subject
        msg.set_content(text)
        host, port = os.environ["SMTP_HOST"], int(os.getenv("SMTP_PORT", "587"))
        cls = smtplib.SMTP_SSL if port == 465 else smtplib.SMTP
        with cls(host, port, timeout=10) as s:
            if port != 465:
                s.starttls()
            if os.getenv("SMTP_USER"):
                s.login(os.environ["SMTP_USER"], os.getenv("SMTP_PASSWORD", ""))
            s.send_message(msg)
    else:
        print(f"[MenuFlow:e-mail simulado] para={to} assunto={subject}\n{text}\n", flush=True)
    return p
