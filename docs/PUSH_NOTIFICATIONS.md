# Mobile push notification setup

The Flutter client integrates Firebase Cloud Messaging (FCM), but push delivery remains inactive until a Firebase app is configured for each target platform and the backend worker has its server-side credentials.

## Android

1. Register the Android application ID from the Gradle configuration in the Firebase project.
2. Download the Firebase Android client configuration and place it at `mobile/android/app/google-services.json`.
3. Enable Firebase Cloud Messaging for the project.
4. Build and test on an Android 13+ device to verify the runtime notification permission prompt.

## iOS

1. Register the iOS bundle identifier in the same Firebase project.
2. Add the Firebase iOS client configuration to `mobile/ios/Runner/GoogleService-Info.plist`.
3. Enable Push Notifications and the required remote-notification background mode in the Apple Developer/Xcode target.
4. Upload an APNs authentication key to Firebase Cloud Messaging and test on a physical iOS device.

The platform client configuration files are environment-specific and should not be committed to the repository. They are not substitutes for the Firebase Admin service-account credentials.

## Backend worker

Apply the reviewed Alembic migration before deploying code that writes the push outbox. Configure `FCM_PROJECT_ID` and `FCM_SERVICE_ACCOUNT_JSON` in the hosting platform's secret store for the separate worker process, then run:

```bash
cd backend
python -m app.push_worker
```

The API can continue serving the in-app notification inbox if Firebase configuration is absent. The worker uses bounded retries and does not log device tokens or credentials. No production migration, Firebase project, APNs key, worker service, or deployment is provisioned by this repository change.
