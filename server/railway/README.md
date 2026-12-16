# AURA Railway staging

For a small private messaging test only. SQLite and media share the single persistent volume. Railway handles TLS. No federation listener, public registration, LiveKit, TURN or dedicated push gateway in this stage.

1. Create an empty Railway project and service, connect umar3767/AURA main as source. Set root directory to /server/railway.
2. Attach a persistent volume mounted at /data. Generate a permanent public domain and set target port 8008. Set PORT=8008 if needed.
3. Deploy. The bootstrap script fails closed until a public domain and the persistent volume are present.
4. Test https://YOUR-DOMAIN/_matrix/client/versions. Create test users via the Synapse registration CLI inside the service (Railway SSH), without publishing passwords or secrets:
   register_new_matrix_user -c /data/homeserver.yaml http://127.0.0.1:8008
5. Select this domain manually in AURA, keeping the existing Matrix.org account intact.

Free resources are limited and not suitable for production. Monitor storage and memory. Back up /data securely, including signing keys, before migrations. Do not change the domain once initialized. The upstream latest release tag is used for initial testing; pin the verified version before production. Never enable public registration without abuse protections.
