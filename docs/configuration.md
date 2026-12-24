# Configuration

## Flutter

Set `BALAY_API_URL` at build time with `--dart-define=BALAY_API_URL=https://api.example.com/api`. The default points to an example domain.

## Rust service

Copy `balay_rust/deploy/.env.example` to a local `.env` file. Set `DATABASE_URL` to your MySQL connection string and configure the following settings as needed.

| Variable | Purpose |
| --- | --- |
| `BIND_ADDR` | HTTP listen address |
| `PUBLIC_BASE_URL` | Public service URL |
| `UPLOADS_DIR` | Upload storage directory |
| `DOWNLOADS_DIR` | Download storage directory |
| `AI_BASE_URL` | Optional AI provider URL |
| `AI_API_KEY` | Optional server-side AI credential |
| `AI_MODEL` | AI model identifier |

With Docker Compose, run from `balay_rust/deploy/` so the local `.env` is available to the service. For a direct binary launch, supply variables through the process environment or a local dotenv file.

## PHP

Set `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` and `DB_PASS` in the server environment. Optional AI settings are `AI_BASE_URL`, `AI_API_KEY` and `AI_MODEL`. The configuration is read by `balay_deploy/api/config.php`.

Never commit real credentials, signing material or environment files.
