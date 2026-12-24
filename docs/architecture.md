# Architecture

Balay contains a Flutter client and two server implementations. Choose the Rust service or PHP deployment according to your hosting environment.

```mermaid
flowchart LR
  C[Flutter Android / Web] -->|HTTP JSON| A[API service]
  A --> DB[(MySQL)]
  A --> AI[Optional AI provider]
  C --> CORE[Local Rust core]
```

## Components

- **Flutter client** in `kikoday/` contains screens, state management, API clients and platform integrations.
- **Rust API** in `balay_rust/crates/balay-api-rs/` uses Axum, Tokio and SQLx. Routes cover authentication, planning, wellness, learning and social features.
- **Rust core** in `balay_rust/crates/balay-core/` contains reusable domain logic and a C ABI for native integration.
- **PHP deployment** in `balay_deploy/api/` provides the PHP API and schema initialization code. The surrounding directory contains a prebuilt Flutter web snapshot.

The client communicates with the configured API URL. Server-side AI credentials belong in the server environment. Review platform-specific integrations before deploying to a new environment.
