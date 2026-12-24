# Rust API overview

The Rust service registers the routes in `balay_rust/crates/balay-api-rs/src/main.rs`. This page lists selected routes for orientation. Consult the route handlers for request and response fields.

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/api/health` | Service health |
| GET | `/api/app/version` | App version information |
| POST | `/api/auth/register` | Register an account |
| POST | `/api/auth/login` | Authenticate |
| POST | `/api/auth/logout` | End a session |
| GET | `/api/me` | Current profile |
| GET | `/api/state` | User state |
| POST | `/api/meals/analyze` | Analyze a meal |
| POST | `/api/water/set` | Update hydration |
| POST | `/api/notes/add` | Add a note |
| GET | `/api/threads` | List conversations |
| GET | `/api/ws` | WebSocket endpoint |

Use the session token as a bearer token for authenticated HTTP requests. Keep tokens out of logs and shared examples.

For a local instance, check the health endpoint after configuring the database and starting the service.

```sh
curl http://127.0.0.1:8080/api/health
```
