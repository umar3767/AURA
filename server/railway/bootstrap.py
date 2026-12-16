"""AURA staging homeserver on Railway; requires a persistent /data volume."""
import os
import pathlib
import re
import secrets
import subprocess
import sys
import yaml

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
os.execv(sys.executable, [sys.executable, "/start.py", "run"])
