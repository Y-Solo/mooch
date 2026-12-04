#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""MOOCH controller — the ONLY container with access to the system bus.

Three roles:
  1. API entry (LAN): IP allowlist + optional token; timestamps every request and
     relays it to the LLM (http://127.0.0.1:8080). Also exposes GET /models and
     POST /models/select (the model catalogue / switch endpoint).
  2. Session watch: as soon as a human opens a session with a seat, it writes the
     /ctrl/stop flag -> the LLM stops Strata (GPU handed back to the desktop).
     When nobody is at the keyboard any more the flag is removed, so the LLM
     starts serving again — no reboot needed.
  3. Idle: nobody logged in AND no request for IDLE_TIMEOUT seconds -> power off
     the PC (logind D-Bus PowerOff, covered by our single polkit rule).

No podman socket, no container API: the cut goes through a plain file — the
smallest possible surface.
"""
import hmac
import http.client
import json
import logging
import os
import re
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

# --- Config (provided by mooch.env via EnvironmentFile) ------------------------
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

CTRL_DIR    = "/ctrl"
STOP_FLAG   = os.path.join(CTRL_DIR, "stop")
TRY_FLAG    = os.path.join(CTRL_DIR, "try")   # a 'mooch try' instance holds the GPU
MODELS_CONF = os.path.join(CTRL_DIR, "models.conf")
KNOWN_LIST  = os.path.join(CTRL_DIR, "known.list")
SETTINGS_CONF = os.path.join(CTRL_DIR, "settings.conf")
POLL_SECS   = 3
# Consecutive "no human session" polls before the LLM is allowed back: debounces a
# fast logout/login so the GPU does not flap.
HUMAN_CLEAR_POLLS = 2

# Never buffer more than this from a client: an oversized body would otherwise
# exhaust our memory. Chat payloads are a few hundred KB at most.
MAX_BODY = 32 * 1024 * 1024
# Model references land in models.conf, which a shell reads: restrict the
# charset (a reference may be "family/size" or a Hugging Face "repo:quant").
NAME_RE  = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._+/:-]{0,127}$")

# Headers we never copy back (we reply with chunked encoding ourselves).
DROP = {"connection", "keep-alive", "proxy-authenticate", "proxy-authorization",
        "te", "trailers", "transfer-encoding", "upgrade", "content-length"}

logging.basicConfig(level=logging.INFO,
                    format="%(asctime)s [controller] %(levelname)s %(message)s")

_last_request = time.time()


def touch():
    global _last_request
    _last_request = time.time()


def llm_state():
    """State for the X-LLM-State header:
       "busy" = a human is using the PC (or a test instance holds the GPU) ->
                the LLM was cut on purpose;
       "free" = nobody -> the LLM is loading OR answering (see /v1/models)."""
    return "busy" if (os.path.exists(STOP_FLAG) or os.path.exists(TRY_FLAG)) else "free"


# --- runtime settings (group-writable, changed with no root; picked up live) --
_settings_cache = {"mtime": None, "data": {}}
_settings_lock = threading.Lock()


def read_settings():
    """Parse /ctrl/settings.conf, re-reading it only when it changed on disk."""
    try:
        st = os.stat(SETTINGS_CONF)
    except OSError:
        return {}
    with _settings_lock:
        if _settings_cache["mtime"] != st.st_mtime_ns:
            data = {}
            try:
                with open(SETTINGS_CONF, "r", encoding="utf-8") as fh:
                    for line in fh:
                        line = line.strip()
                        if not line or line.startswith("#") or "=" not in line:
                            continue
                        key, val = line.split("=", 1)
                        data[key.strip()] = val.strip()
            except OSError:
                return dict(_settings_cache["data"])
            _settings_cache.update(mtime=st.st_mtime_ns, data=data)
        return dict(_settings_cache["data"])


def setting(key, default):
    return read_settings().get(key, default)


def idle_limit():
    """Seconds of inactivity before power-off; 0 disables automatic power-off."""
    try:
        return int(setting("IDLE_TIMEOUT", IDLE_TIMEOUT))
    except (TypeError, ValueError):
        return IDLE_TIMEOUT


def allowed_clients():
    raw = setting("ALLOWED_CLIENTS", "").strip()
    if raw:
        return {c.strip() for c in raw.split(",") if c.strip()}
    return ALLOWED


# --- models.conf / known.list helpers ---------------------------------------
def read_models_conf():
    cfg = {}
    try:
        with open(MODELS_CONF, "r", encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                key, val = line.split("=", 1)
                cfg[key.strip()] = val.strip()
    except OSError:
        pass
    return cfg


def read_known():
    try:
        with open(KNOWN_LIST, "r", encoding="utf-8") as fh:
            return [ln.strip() for ln in fh if ln.strip()]
    except OSError:
        return []


def _write_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        fh.write(text)
    os.chmod(tmp, 0o664)   # group-writable (shared control dir)
    os.replace(tmp, path)


def write_models_conf(family, model):
    """Set FAMILY/MODEL, keep the other keys. The LLM supervisor picks it up."""
    cfg = read_models_conf()
    cfg["FAMILY"] = family
    cfg["MODEL"] = model
    cfg.setdefault("CONTEXT", "256k")
    cfg.setdefault("KV", "q4_0")
    cfg.setdefault("VISION", "off")
    lines = ["# Managed by mooch — change with: mooch pull <model>", "",
             "REF=%s/%s" % (family, model)]
    for key in ("FAMILY", "MODEL", "CONTEXT", "KV", "VISION"):
        lines.append("%s=%s" % (key, cfg.get(key, "")))
    _write_atomic(MODELS_CONF, "\n".join(lines) + "\n")
    ref = "%s/%s" % (family, model)
    known = read_known()
    if ref not in known:
        known.append(ref)
        try:
            _write_atomic(KNOWN_LIST, "\n".join(known) + "\n")
        except OSError:
            pass


# --- Role 2/3: the watch loop ------------------------------------------------
def human_session_present():
    """Is a human logged in (a session WITH a seat, user not excluded)?"""
    try:
        r = subprocess.run(
            ["loginctl", "list-sessions", "--no-legend", "--no-pager"],
            capture_output=True, text=True, timeout=10)
    except Exception as exc:  # noqa: BLE001
        logging.warning("loginctl list-sessions failed: %s", exc)
        return False
    if r.returncode != 0:
        logging.warning("loginctl rc=%s: %s", r.returncode,
                        (r.stderr or r.stdout or "").strip())
        return False
    for line in r.stdout.splitlines():
        # SESSION UID USER SEAT LEADER CLASS TTY IDLE SINCE
        cols = line.split()
        if len(cols) < 4:
            continue
        user, seat = cols[2], cols[3]
        # "gdm" / "gdm-greeter" (recent GNOME) is not a human.
        if seat not in ("-", "") and user not in NON_HUMAN and not user.startswith("gdm"):
            logging.info("human session: user=%s seat=%s", user, seat)
            return True
    return False


def poweroff():
    # NB: "loginctl poweroff" no longer exists (systemd >= 25x: unknown verb).
    # We call the logind D-Bus action, covered by our polkit rule.
    cmds = [
        ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
         "org.freedesktop.login1.Manager", "PowerOff", "b", "false"],
        ["systemctl", "poweroff"],   # fallback
    ]
    for cmd in cmds:
        try:
            r = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
        except Exception as exc:  # noqa: BLE001
            logging.warning("%s: exception %s", cmd[0], exc)
            continue
        if r.returncode == 0:
            logging.info("power-off requested via %s", " ".join(cmd))
            return True
        logging.warning("%s failed (rc=%s): %s", " ".join(cmd),
                        r.returncode, (r.stderr or "").strip())
    return False


def watch_loop():
    no_human = 0
    while True:
        try:
            if human_session_present():
                no_human = 0
                if not os.path.exists(STOP_FLAG):
                    open(STOP_FLAG, "w").close()
                    logging.info("human logged in -> wrote %s: cutting the LLM", STOP_FLAG)
            else:
                no_human += 1
                # Nobody at the keyboard: let the LLM serve again (after a short
                # debounce). The LLM supervisor starts Strata as soon as the flag
                # is gone; the GPU is free by then (the test instance, if any,
                # holds /ctrl/try and keeps it stopped).
                if no_human >= HUMAN_CLEAR_POLLS and os.path.exists(STOP_FLAG):
                    try:
                        os.remove(STOP_FLAG)
                        logging.info("no human session -> cleared %s: the LLM may serve again",
                                     STOP_FLAG)
                    except OSError as exc:
                        logging.warning("cannot clear %s: %s", STOP_FLAG, exc)
                idle = time.time() - _last_request
                limit = idle_limit()
                if limit > 0 and idle > limit:
                    logging.info("nobody logged in and idle for %.0fs -> power off", idle)
                    if poweroff():
                        time.sleep(120)   # do not insist while shutting down
        except Exception as exc:  # noqa: BLE001
            logging.warning("watch loop: %s", exc)
        time.sleep(POLL_SECS)


# --- Role 1: the API entry (proxy to the LLM + model endpoints) --------------
class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    # Bound a stalled socket: BaseHTTPRequestHandler turns this into a clean
    # connection close instead of a thread held open indefinitely.
    timeout = 300

    def log_message(self, *args):
        pass

    def _check_client(self):
        ip = self.client_address[0]
        if ip not in allowed_clients():
            logging.warning("rejected IP %s", ip)
            self.send_error(403, "forbidden")
            return False
        if CLIENT_KEY:
            # Compare as BYTES: header values arrive latin-1 decoded, and
            # compare_digest() raises TypeError on non-ASCII str — otherwise one
            # crafted header would crash the request handler.
            given = (self.headers.get("Authorization") or "").encode("latin-1", "ignore")
            if not hmac.compare_digest(given, b"Bearer " + CLIENT_KEY.encode()):
                self.send_error(401, "unauthorized")
                return False
        return True

    def _body(self):
        """Read the request body, refusing malformed or oversized ones.

        Returns the bytes, b"" when there is no body, or None when the request
        was already rejected (the error response has been sent)."""
        raw_len = self.headers.get("Content-Length")
        if raw_len is None:
            return b""
        try:
            length = int(raw_len)
        except ValueError:
            self.send_error(400, "bad Content-Length")
            return None
        if length < 0 or length > MAX_BODY:
            logging.warning("refused a %s-byte body from %s", raw_len, self.client_address[0])
            self.send_error(413, "request body too large")
            return None
        return self.rfile.read(length) if length else b""

    def _json(self, status, payload):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("X-LLM-State", llm_state())
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _config(self):
        if not self._check_client():
            return
        self._json(200, {
            "idle_timeout": idle_limit(),
            "proxy_port": PROXY_PORT,
            "allowed_clients": sorted(allowed_clients()),
            "auth": "token" if CLIENT_KEY else "allowlist-only",
        })

    def _models(self):
        if not self._check_client():
            return
        cfg = read_models_conf()
        self._json(200, {
            "object": "list",
            "engine": setting("ENGINE", "strata"),
            "active": {"family": cfg.get("FAMILY", ""), "model": cfg.get("MODEL", "")},
            "known": read_known(),
            "state": llm_state(),
        })

    def _select_model(self):
        if not self._check_client():
            return
        raw = self._body()
        if raw is None:
            return
        try:
            data = json.loads(raw or b"{}")
            family = str(data.get("family", "")).strip()
            model = str(data.get("model", "")).strip()
        except Exception:  # noqa: BLE001
            self.send_error(400, "bad json")
            return
        if not NAME_RE.match(family) or not NAME_RE.match(model):
            self.send_error(400, "family and model must start with a letter or digit, "
                                 "use only A-Za-z0-9._+- and be at most 64 chars")
            return
        try:
            write_models_conf(family, model)
        except OSError as exc:
            logging.warning("cannot write models.conf: %s", exc)
            self.send_error(500, "cannot write models.conf")
            return
        touch()
        logging.info("model selected -> %s/%s (Strata will restart)", family, model)
        self._json(200, {"ok": True, "family": family, "model": model})

    def _forward(self):
        if not self._check_client():
            return

        body = self._body()
        if body is None:
            return            # rejected (413/400): do NOT rearm the idle timer
        body = body or None   # no body at all -> let the upstream decide

        # Any accepted request rearms the idle timer (even if the LLM is still
        # loading and answers 503).
        touch()
        headers = {k: v for k, v in self.headers.items() if k.lower() not in DROP}
        if UPSTREAM_KEY:
            headers["Authorization"] = f"Bearer {UPSTREAM_KEY}"
        try:
            conn = http.client.HTTPConnection(LLM_HOST, LLM_PORT, timeout=1800)
            conn.request(self.command, self.path, body=body, headers=headers)
            resp = conn.getresponse()
        except Exception as exc:  # noqa: BLE001
            logging.warning("LLM unreachable: %s", exc)
            body = b"LLM unavailable"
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
        path = self.path.split("?", 1)[0]
        if path.startswith("/health"):
            # Liveness probe: no token required (so a liveness ping can never be
            # mistaken for "use"), but the IP allowlist still applies.
            if self.client_address[0] not in allowed_clients():
                logging.warning("rejected IP %s (/health)", self.client_address[0])
                self.send_error(403, "forbidden")
                return
            self.send_response(200)
            self.send_header("X-LLM-State", llm_state())
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"ok")
            return
        if path.rstrip("/") == "/models":
            self._models()
            return
        if path.rstrip("/") == "/config":
            self._config()
            return
        self._forward()

    def do_POST(self):
        path = self.path.split("?", 1)[0]
        if path.rstrip("/") == "/models/select":
            self._select_model()
            return
        self._forward()


def main():
    # Fresh boot: start with both flags cleared (a stale /ctrl/try would hold the
    # GPU forever).
    for flag in (STOP_FLAG, TRY_FLAG):
        try:
            os.remove(flag)
        except OSError:
            pass
    logging.info("starting: port=%d LLM=%s:%d idle=%ds allowlist=%s token=%s",
                 PROXY_PORT, LLM_HOST, LLM_PORT, IDLE_TIMEOUT,
                 sorted(ALLOWED), "yes" if CLIENT_KEY else "no")
    threading.Thread(target=watch_loop, daemon=True).start()
    ThreadingHTTPServer(("0.0.0.0", PROXY_PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
