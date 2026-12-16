# AURA homeserver — staging (not deployed)

Independent Matrix homeserver for the AURA Android client. This is a first-stage deployment template for messaging, encrypted rooms and media. It does NOT yet provide a dedicated MatrixRTC/LiveKit, TURN or push gateway. Do not switch existing users until these functions are tested.

## Requirements

- Linux VPS, Docker Engine + Compose v2, a permanent public DNS hostname with A/AAAA pointing to the host, incoming TCP 80/443 (and restricted SSH). Suggested trial capacity: 2 vCPU, 4 GB RAM, 40 GB persistent storage; adjust for use.
- DNS hostname is part of Matrix IDs and cannot casually be changed. Existing matrix.org identities remain on matrix.org.
- No secrets in this public repo. Keep .env, database backups and Synapse signing keys private.

## Initial deployment (run on host, not GitHub Actions)

```sh
cd server
cp .env.example .env
chmod 600 .env
# Edit .env: set AURA_DOMAIN and a new random POSTGRES_PASSWORD.
# Generate the password locally with: openssl rand -hex 32
docker compose config --quiet
docker compose run --rm --no-deps synapse generate
docker compose run --rm --no-deps --entrypoint python synapse /bootstrap/configure.py
docker compose up -d
docker compose ps
```

Only run the generation/configuration steps for a fresh deployment, not on an existing database. Back up all persistent volumes before upgrades. Verify the pinned Synapse version against security advisories before public deployment.

## Accounts and checks

Registration is closed by default. Create a test account interactively, without putting passwords in shell history:
```sh
docker compose exec synapse register_new_matrix_user -c /data/homeserver.yaml http://localhost:8008
```
Choose no for admin unless creating a dedicated administrator account.

Replace the example hostname below with the configured domain:
```sh
curl -fsS https://matrix.example.com/_matrix/client/versions
curl -fsS https://matrix.example.com/.well-known/matrix/client
```
In AURA select the new hostname manually and sign in using the newly created account. Keep the Matrix.org account and application unchanged during staging.

## Before switching to production

- Confirm TLS, account creation, encrypted messages and media; test federation if needed.
- Deploy and configure MatrixRTC LiveKit + authorization service; add TURN if needed. Test calls across mobile networks.
- Validate background notifications and decide on independent push infrastructure.
- Configure secure backups, monitoring, abuse prevention and account recovery. Test restoration.
- Never publish admin credentials, access tokens, signing keys or database exports.

References: https://element-hq.github.io/synapse/latest/setup/installation.html ; https://github.com/element-hq/lk-jwt-service/blob/main/docs/deployment.md
