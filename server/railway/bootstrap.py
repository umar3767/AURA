"""AURA staging homeserver on Railway; requires a persistent /data volume."""
import os
import pathlib
import re
import secrets
import subprocess
import sys
import yaml

# Private one-time account creation. No passwords or tokens are logged.
def provision_first_user():
    import hashlib
    import hmac
    import json
    import time
    import urllib.error
    import urllib.request

    username = os.environ.get("AURA_FIRST_USERNAME", "aura_test")
    password = os.environ.get("AURA_FIRST_PASSWORD", "")
    if not re.fullmatch(r"[a-z0-9._=-]{1,64}", username) or not 12 <= len(password) <= 72 or len(password.encode("utf-8")) > 72:
        print("AURA provisioning: invalid username or password length.", flush=True)
        return
    marker = pathlib.Path("/data/.aura-first-user-created")
    if marker.exists():
        print("AURA provisioning: already completed; no password reset.", flush=True)
        return
    secret = yaml.safe_load(pathlib.Path("/data/homeserver.yaml").read_text())["registration_shared_secret"]
    base = "http://127.0.0.1:8008"
    def request(path, payload=None, token=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        req = urllib.request.Request(base + path, data=None if payload is None else json.dumps(payload).encode(), headers=headers)
        with urllib.request.urlopen(req, timeout=12) as response:
            return json.load(response)
    path = "/_synapse/admin/v1/register"
    for attempt in range(60):
        try:
            nonce = request(path)["nonce"]
            break
        except (OSError, ValueError, KeyError):
            time.sleep(2)
    else:
        print("AURA provisioning: local registration endpoint unavailable.", flush=True)
        return
    mac = hmac.new(secret.encode(), b"\0".join(x.encode() for x in (nonce, username, password, "notadmin")), hashlib.sha1).hexdigest()
    try:
        result = request(path, {"nonce":nonce, "username":username, "password":password, "admin":False, "mac":mac})
    except urllib.error.HTTPError as exc:
        print(f"AURA provisioning: registration refused (HTTP {exc.code}); no existing account was modified.", flush=True)
        return
    except (OSError, ValueError):
        print("AURA provisioning: registration request failed; check account before retry.", flush=True)
        return
    marker.write_text("created\n")
    marker.chmod(0o600)
    if result.get("access_token"):
        try:
            request("/_matrix/client/v3/logout", {}, result["access_token"])
        except (OSError, ValueError):
            print("AURA provisioning: registration session logout could not be verified.", flush=True)
    print("AURA provisioning: ordinary account created successfully.", flush=True)

if len(sys.argv) == 2 and sys.argv[1] == "--provision-first-user":
    provision_first_user()
    sys.exit(0)

domain = os.environ.get("AURA_DOMAIN") or os.environ.get("RAILWAY_PUBLIC_DOMAIN", "")
if not re.fullmatch(r"[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}", domain):
    raise SystemExit("Generate a permanent Railway public domain before deployment.")
if os.environ.get("RAILWAY_VOLUME_MOUNT_PATH") != "/data":
    raise SystemExit("Attach a Railway persistent volume at /data before deployment.")
os.environ.update(SYNAPSE_SERVER_NAME=domain, SYNAPSE_REPORT_STATS="no",
                  SYNAPSE_CONFIG_PATH="/data/homeserver.yaml",
                  SYNAPSE_HTTP_PORT="8008")
os.environ.setdefault("SYNAPSE_CACHE_FACTOR", "0.2")
p = pathlib.Path("/data/homeserver.yaml")
if not p.exists():
    subprocess.run([sys.executable, "/start.py", "generate"], check=True)
cfg = yaml.safe_load(p.read_text())
if cfg["server_name"] != domain:
    raise SystemExit("Existing Matrix server name differs; keep its original domain.")
cfg.update(public_baseurl=f"https://{domain}/", report_stats=False,
           enable_registration=False, allow_guest_access=False,
           url_preview_enabled=False, max_upload_size="10M",
           database={"name":"sqlite3","args":{"database":"/data/homeserver.db"}},
           listeners=[{"port":8008,"tls":False,"type":"http","x_forwarded":True,
                       "bind_addresses":["0.0.0.0"],
                       "resources":[{"names":["client"],"compress":False}]}])
cfg.setdefault("registration_shared_secret", secrets.token_hex(32))
tmp = p.with_suffix(".tmp")
tmp.write_text(yaml.safe_dump(cfg, sort_keys=False))
tmp.chmod(0o600)
if os.geteuid() == 0:
    os.chown(tmp, int(os.environ.get("UID", "991")), int(os.environ.get("GID", "991")))
tmp.replace(p)
print("AURA staging configuration ready; public registration closed.", flush=True)
if os.environ.get("AURA_FIRST_PASSWORD"):
    child_env = os.environ.copy()
    subprocess.Popen([sys.executable, __file__, "--provision-first-user"], env=child_env)
    os.environ.pop("AURA_FIRST_PASSWORD", None)
    os.environ.pop("AURA_FIRST_USERNAME", None)
os.execv(sys.executable, [sys.executable, "/start.py", "run"])
