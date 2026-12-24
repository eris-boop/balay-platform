# Balay

A productivity and wellness application with a Flutter client, a Rust API and core library, and a PHP/web deployment.

## Project layout

| Directory | Contents |
| --- | --- |
| `kikoday/` | Flutter Android and web client, UI and widget tests |
| `balay_rust/` | Rust workspace with the API service and reusable core |
| `balay_deploy/` | Flutter web build and PHP API deployment files |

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
