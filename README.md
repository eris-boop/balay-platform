# Balay

**A cross-platform productivity and wellness app built with Flutter, Rust and PHP.**

[![MIT License](https://img.shields.io/github/license/eris-boop/balay-platform)](LICENSE)
[![Checks](https://github.com/eris-boop/balay-platform/actions/workflows/checks.yml/badge.svg)](https://github.com/eris-boop/balay-platform/actions/workflows/checks.yml)
[![Latest release](https://img.shields.io/github/v/release/eris-boop/balay-platform)](https://github.com/eris-boop/balay-platform/releases/latest)

Balay brings together daily planning, wellness tracking, focus tools, learning activities and chat in a Flutter client. The repository includes a Rust API and reusable core library, plus a PHP API and a prebuilt web deployment.

[Download the Android APK](https://github.com/eris-boop/balay-platform/releases/latest) Â· [Getting started](#getting-started) Â· [Deployment guide](balay_rust/deploy/README_DEPLOY_ID.md) Â· [License](LICENSE)

## Arsitektur

Klien Flutter memakai API yang dipilih untuk deployment. Rust core menyediakan logika domain yang dapat digunakan secara lokal.

```mermaid
flowchart LR
  C[Flutter mobile and web] --> R[Rust API]
  C --> P[PHP API]
  R --> D[(MySQL)]
  P --> D
  C --> K[Rust core integration]
```

## Features

- Daily notes, calendars and focus sessions
- Wellness, hydration and running tracking
- Learning activities and progress views
- Chat and AI coach integrations
- Flutter Android and web clients with server-side API options

## Technology stack

| Layer | Technology |
| --- | --- |
| Client | Flutter, Dart |
| API and core | Rust, Axum, MySQL, WebAssembly |
| Web deployment | Flutter web, PHP, Apache |
| Deployment | Docker Compose, Nginx, systemd |


## Project layout

| Directory | Contents |
| --- | --- |
| `kikoday/` | Flutter Android and web client, UI and widget tests |
| `balay_rust/` | Rust workspace with the API service and reusable core |
| `balay_deploy/` | Flutter web build and PHP API deployment files |

## Documentation

- [Architecture](docs/architecture.md)
- [API overview](docs/api.md)
- [Configuration reference](docs/configuration.md)
- [Deployment guide](balay_rust/deploy/README_DEPLOY_ID.md)
- [Contributing](CONTRIBUTING.md)
- [Security policy](SECURITY.md)

## Getting started

### Flutter client

Install Flutter and the Android SDK if targeting Android.

```sh
cd kikoday
flutter pub get
flutter test
flutter run --dart-define=BALAY_API_URL=https://api.example.com/api
```

Replace the example URL with your own API endpoint. The web deployment directory contains a prebuilt snapshot. Rebuild the client when changing its configuration.

### Rust service

Install Rust and provide a MySQL connection string and the required server settings.

```sh
cd balay_rust
cargo test --workspace
cp deploy/.env.example deploy/.env
```

Edit `deploy/.env` locally, then run `docker compose up --build` from `deploy/` with Docker installed. See [the deployment guide](balay_rust/deploy/README_DEPLOY_ID.md) for additional options.

### PHP deployment

Configure the server environment variables used by `balay_deploy/api/config.php` before serving the PHP API. The file contains defaults and variable names only. Configure HTTPS and restrict access to server-side configuration and uploaded files.

## Security

Keep database credentials, AI API keys, signing keys and real environment files outside Git. Rotate any credential that has been exposed. Review deployment access controls and authentication before using the service with real accounts.

## Development

Run Flutter tests with `flutter test` in `kikoday/` and Rust tests with `cargo test --workspace` in `balay_rust/`. Contributions can be proposed through pull requests.

## License

Balay is available under the [MIT License](LICENSE). Third-party components and assets remain subject to their respective licenses.
