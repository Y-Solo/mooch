#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Contrôleur « LLM headless » — le SEUL conteneur avec accès au bus système.

Trois rôles :
  1. Entrée API (LAN) : allowlist IP + token optionnel ; horodate chaque
     requête ; relaie vers le LLM (http://127.0.0.1:8080).
  2. Surveillance des sessions : dès qu'un humain ouvre une session avec un
     siège (seat), on pose le drapeau /ctrl/stop -> le conteneur LLM s'arrête
     de lui-même (GPU rendu au desktop). Le drapeau n'est jamais relevé :
     une fois le desktop pris, le LLM reste coupé jusqu'au prochain boot.
  3. Idle : personne connecté ET aucune requête depuis IDLE_TIMEOUT secondes
     -> extinction du PC (loginctl poweroff).

Aucun socket podman, aucune API de conteneur : la coupure passe par un simple
fichier, la plus petite surface possible.
"""
import http.client
import logging
import os
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

# --- Config (fournie par llm.env via EnvironmentFile) -----------------------
PROXY_PORT   = int(os.environ.get("PROXY_PORT", "8081"))
LLM_HOST     = os.environ.get("LLM_HOST", "127.0.0.1")
LLM_PORT     = int(os.environ.get("LLM_PORT", "8080"))
UPSTREAM_KEY = os.environ.get("API_KEY", "").strip()
CLIENT_KEY   = os.environ.get("CLIENT_API_KEY", "").strip()
IDLE_TIMEOUT = int(os.environ.get("IDLE_TIMEOUT", "60"))
NON_HUMAN    = {u.strip() for u in
                os.environ.get("NON_HUMAN_USERS", "llm,gdm").split(",") if u.strip()}
ALLOWED      = {c.strip() for c in os.environ.get(
                "ALLOWED_CLIENTS", "192.168.10.76,127.0.0.1,::1").split(",") if c.strip()}

STOP_FLAG = "/ctrl/stop"
POLL_SECS = 3

# En-têtes qu'on ne recopie jamais (on renvoie nous-mêmes en chunked).
DROP = {"connection", "keep-alive", "proxy-authenticate", "proxy-authorization",
        "te", "trailers", "transfer-encoding", "upgrade", "content-length"}

logging.basicConfig(level=logging.INFO,
                    format="%(asctime)s [controller] %(levelname)s %(message)s")

_last_request = time.time()


def touch():
    global _last_request
    _last_request = time.time()


def llm_state():
    """État du LLM pour l'en-tête X-LLM-State :
       « busy » = un humain utilise le PC -> LLM coupé volontairement (définitif) ;
       « free » = personne -> le LLM charge OU répond (voir /v1/models)."""
    return "busy" if os.path.exists(STOP_FLAG) else "free"


# --- Rôle 2/3 : boucle de surveillance --------------------------------------
def human_session_present():
    """Un humain est-il connecté (session AVEC siège, utilisateur non exclu) ?"""
    try:
        r = subprocess.run(
            ["loginctl", "list-sessions", "--no-legend", "--no-pager"],
            capture_output=True, text=True, timeout=10)
    except Exception as exc:  # noqa: BLE001
        logging.warning("loginctl list-sessions a échoué : %s", exc)
        return False
    if r.returncode != 0:
        logging.warning("loginctl rc=%s : %s", r.returncode,
                        (r.stderr or r.stdout or "").strip())
        return False
    for line in r.stdout.splitlines():
        # SESSION UID USER SEAT LEADER CLASS TTY IDLE SINCE
        cols = line.split()
        if len(cols) < 4:
            continue
        user, seat = cols[2], cols[3]
        # « gdm » / « gdm-greeter » (GNOME récent) : ce n'est pas un humain.
        if seat not in ("-", "") and user not in NON_HUMAN and not user.startswith("gdm"):
            logging.info("session humaine : user=%s seat=%s", user, seat)
            return True
    return False


def poweroff():
    # NB : « loginctl poweroff » n'existe plus (systemd >= 25x : verbe inconnu).
    # On appelle l'action D-Bus de logind, couverte par notre règle polkit.
    cmds = [
        ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
         "org.freedesktop.login1.Manager", "PowerOff", "b", "false"],
        ["systemctl", "poweroff"],   # repli
    ]
    for cmd in cmds:
        try:
            r = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
        except Exception as exc:  # noqa: BLE001
            logging.warning("%s : exception %s", cmd[0], exc)
            continue
        if r.returncode == 0:
            logging.info("extinction demandée via %s", " ".join(cmd))
            return True
        logging.warning("%s a échoué (rc=%s) : %s", " ".join(cmd),
                        r.returncode, (r.stderr or "").strip())
    return False


def watch_loop():
    while True:
        try:
            if human_session_present():
                if not os.path.exists(STOP_FLAG):
                    open(STOP_FLAG, "w").close()
                    logging.info("humain connecté -> drapeau %s posé : arrêt du LLM",
                                 STOP_FLAG)
            else:
                idle = time.time() - _last_request
                if idle > IDLE_TIMEOUT:
                    logging.info("personne connecté et idle depuis %.0fs -> extinction",
                                 idle)
                    if poweroff():
                        time.sleep(120)   # évite d'insister pendant l'extinction
        except Exception as exc:  # noqa: BLE001
            logging.warning("boucle de surveillance : %s", exc)
        time.sleep(POLL_SECS)


# --- Rôle 1 : entrée API (proxy vers le LLM) --------------------------------
class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def _forward(self):
        ip = self.client_address[0]
        if ip not in ALLOWED:
            logging.warning("refus IP %s", ip)
            self.send_error(403, "forbidden")
            return
        if CLIENT_KEY and self.headers.get("Authorization") != f"Bearer {CLIENT_KEY}":
            self.send_error(401, "unauthorized")
            return

        # Toute requête légitime réarme le minuteur d'inactivité (même si le
        # LLM est encore en train de charger et répond 503).
        touch()

        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length else None
        headers = {k: v for k, v in self.headers.items() if k.lower() not in DROP}
        if UPSTREAM_KEY:
            headers["Authorization"] = f"Bearer {UPSTREAM_KEY}"
        try:
            conn = http.client.HTTPConnection(LLM_HOST, LLM_PORT, timeout=1800)
            conn.request(self.command, self.path, body=body, headers=headers)
            resp = conn.getresponse()
        except Exception as exc:  # noqa: BLE001
            logging.warning("LLM injoignable : %s", exc)
            body = b"LLM indisponible"
            self.send_response(503)
            self.send_header("X-LLM-State", llm_state())
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return

        self.send_response(resp.status)
        self.send_header("X-LLM-State", llm_state())
        for k, v in resp.getheaders():
            if k.lower() in DROP:
                continue
            self.send_header(k, v)
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        try:
            while True:
                chunk = resp.read(8192)
                if not chunk:
                    break
                self.wfile.write(b"%x\r\n" % len(chunk) + chunk + b"\r\n")
                self.wfile.flush()
            self.wfile.write(b"0\r\n\r\n")
            self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            conn.close()

    def do_GET(self):
        if self.path.startswith("/health"):
            self.send_response(200)
            self.send_header("X-LLM-State", llm_state())
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"ok")
            return
        self._forward()

    def do_POST(self):
        self._forward()


def main():
    # Boot neuf : on repart drapeau levé.
    try:
        os.remove(STOP_FLAG)
    except FileNotFoundError:
        pass
    logging.info("démarrage : port=%d LLM=%s:%d idle=%ds allowlist=%s token=%s",
                 PROXY_PORT, LLM_HOST, LLM_PORT, IDLE_TIMEOUT,
                 sorted(ALLOWED), "oui" if CLIENT_KEY else "non")
    threading.Thread(target=watch_loop, daemon=True).start()
    ThreadingHTTPServer(("0.0.0.0", PROXY_PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
