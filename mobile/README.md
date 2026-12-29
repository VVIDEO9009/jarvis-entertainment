# JARVIS ENTERTAINMENT Mobile

Flutter application for Android and iOS.

## Run locally

From this directory:

```bash
flutter pub get
flutter run
```

The default API URL is `http://10.0.2.2:8000` for an Android emulator. For a physical phone, use your computer's LAN IP:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

For a deployed API, pass its HTTPS origin using `API_BASE_URL`.

The app includes artist and hirer registration forms and a basic login form. The API must be running and configured with `JWT_SECRET`. Secure token storage and role-based dashboards are next steps.
