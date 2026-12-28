# Doom Ticket server

Dart, Serverpod 4.0.3 and PostgreSQL. The iOS and macOS clients use the web listener and the [JSON API](../../docs/api.md). The generated Dart client is part of the Serverpod workspace.

## Development

Run these commands inside `backend/backend_server` with Dart 3.12.2 or newer and a matching Serverpod CLI.

```sh
dart pub get
dart run tool/setup.dart
dart analyze
dart test
```

Setup writes a local `config/passwords.yaml` only when absent. It generates independent random secrets for development and tests. Keep this file out of source control. The test runner provisions temporary PostgreSQL databases, applies the migration and exercises both the business logic and a real HTTP listener. No external AI calls or personal media are used.

Run `serverpod start` here to serve the development API at `http://127.0.0.1:8082/v1/`. For a live HTTP check from another terminal, run the following command in the same directory.

```sh
dart run tool/smoke.dart http://127.0.0.1:8082
```

The smoke tool accepts a server origin and creates a new random test identity. It checks login from both platforms, logout, ticket accounting, delayed edits, concurrent requests, usage synchronization, location, media review, and analytics. Review decisions use controlled test inputs. The tool deletes the temporary identity in a finally block and verifies that both devices lose access. It also checks that the former list, completion and duration UUIDs all return HTTP 404.

## Operations

The configured Cloud project belongs to the original operator. Use a separate project if deploying a fork. Cloud provides its own database, secrets and production configuration. For self-hosting, replace the example hosts and Postgres settings in `config/production.yaml` and configure the corresponding deployment secrets. The Dockerfile uses `backend/` as build context. Run migrations during deployment before handling traffic.

Authentication needs two stable, independently random values named `emailSecretHashPepper` and `serverSideSessionKeyHashPepper`. Preserve both across releases. Generate them once in the deployment secret manager. The server uses [Serverpod's direct email account API](https://docs.serverpod.dev/concepts/authentication/providers/email/admin-operations), its password login and revocable server-side sessions. It does not send or accept verification codes. An email address is a login name, with no proof of mailbox ownership. Do not use it for account recovery or as proof of identity elsewhere.

The API stores compressed evidence separately from review history. A final photo decision deletes the image in the same database transaction that records the outcome. On a recoverable command error the photo stays available for a retry. A video review stores only timing and outcome metadata. The server does not receive video frames. Account deletion cascades from the Serverpod identity through application records.

The business rules live in `lib/src/`. The account row is locked for each transaction, so concurrent requests share one ordering across replicas. The account time zone determines day boundaries. Day totals hold per-platform usage watermarks, daily counter values and fractional remainders. Tickets record issuance and one irreversible redemption with a server deadline. Reviews reserve capacity before the worker starts, use a 15-minute lease and freeze the reward at submission. Keep bot and Keychain credentials, review leases and photos out of logs.
