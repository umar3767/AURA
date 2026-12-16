"""Configure a freshly generated Synapse homeserver. Run inside its container."""
import os
import pathlib
import secrets
import yaml

domain = os.environ["AURA_DOMAIN"]
password = os.environ["POSTGRES_PASSWORD"]
if domain == "matrix.example.com" or not password or len(password) < 24:
    raise SystemExit("Set a real permanent DNS name and a strong database password.")
p = pathlib.Path("/data/homeserver.yaml")
cfg = yaml.safe_load(p.read_text())
if cfg.get("server_name") != domain:
    raise SystemExit("Server name mismatch: do not rename an existing homeserver.")
cfg["public_baseurl"] = f"https://{domain}/"
cfg["enable_registration"] = False
cfg["allow_guest_access"] = False
cfg["report_stats"] = False
cfg["url_preview_enabled"] = False
cfg.setdefault("registration_shared_secret", secrets.token_hex(32))
cfg["database"] = {
    "name": "psycopg2",
    "args": {"user": "synapse", "password": password, "database": "synapse",
             "host": "db", "port": 5432, "cp_min": 2, "cp_max": 10},
}
cfg["listeners"] = [{
    "port": 8008, "tls": False, "type": "http", "x_forwarded": True,
    "bind_addresses": ["0.0.0.0"],
    "resources": [{"names": ["client", "federation"], "compress": False}],
}]
p.write_text(yaml.safe_dump(cfg, sort_keys=False))
p.chmod(0o600)
print("Synapse configuration prepared.")
