# JARVIS ENTERTAINMENT Mobile

Flutter client for the JARVIS ENTERTAINMENT artist and hirer marketplace, targeting Android and iOS.

## Current implementation

The mobile app includes:
- Artist and hirer registration and email/password login.
- Secure authentication-token storage and role-aware dashboards.
- Artist profiles, portfolio/media flows, casting discovery and applications.
- In-app notifications and push-notification client integration.
- Wallet balance and transaction-history views (read-only).

Email verification and password-reset codes are separate account-security flows. **OTP-based login is not implemented and must not be added.**

The wallet UI is read-only. Adding money, withdrawals, and live payment processing are not enabled.

## Run locally

From this directory:

```bash
flutter pub get
flutter run
```

The default API URL is `http://10.0.2.2:8000`, intended for an Android emulator talking to a backend running on the host computer.

For a physical device, use a backend URL reachable from that device (for example, the computer's LAN IP on the same network):

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

For a deployed backend, pass its HTTPS origin:

```bash
flutter run --dart-define=API_BASE_URL=https://your-api.example
```

Release builds fail closed unless `API_BASE_URL` is explicitly supplied as a valid HTTPS origin. For example:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://your-api.example
```

Replace the example host with the actual backend address; no production API host is configured by this repository. Do not use the Android emulator address as an iOS or physical-device URL. CI artifacts are compilation checks only and must not be distributed as production builds.

## CI builds

The repository CI runs Flutter analysis, Android debug builds, an unsigned Android release build, and an iOS build without code signing. A successful unsigned build validates compilation only; it does not provide release signing, App Store readiness, or physical-device runtime validation. Never use the Android debug keystore for a release build.

## Configuration and secrets

Do not commit API credentials, Firebase service-account keys, signing keys, or real user data. Supply environment-specific configuration through secure CI/hosting secrets or local untracked configuration. See the repository and backend documentation for backend setup.
