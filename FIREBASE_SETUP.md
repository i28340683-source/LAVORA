# LAVORA backend setup

This repository now contains a secure starter backend for Firebase Authentication,
Cloud Firestore and LiveKit room access. It is not a production launch until the
external projects below are created and configured.

## 1. Firebase project

1. Create a Firebase project at https://console.firebase.google.com/.
2. Register the Android application using the exact Android applicationId from
   the generated `android/app/build.gradle` (or `build.gradle.kts`).
3. Register the iOS application using the exact bundle identifier when iOS is ready.
4. Enable Email/Password in Authentication -> Sign-in method.
5. Install FlutterFire CLI and run `flutterfire configure` from the Flutter project root.
   Commit the generated `lib/firebase_options.dart`; it contains public client
   configuration, not server credentials.
6. Update `lib/main.dart` to initialize Firebase with
   `DefaultFirebaseOptions.currentPlatform` from the generated file.
7. In Firebase Console, create the Firestore database and Storage bucket.
8. Deploy rules and indexes with `firebase deploy --only firestore:rules,firestore:indexes`.

Do not use open/test Firestore rules in production. The rules in this repository
keep roles, balances, gifts, transactions, withdrawals and room writes server-only.

## 2. LiveKit voice service

1. Create a LiveKit Cloud project at https://cloud.livekit.io/ (or operate a secured
   LiveKit server).
2. Copy the server URL, API key and API secret from that project.
3. Set secrets from the repository root:
   `firebase functions:secrets:set LIVEKIT_API_KEY`
   `firebase functions:secrets:set LIVEKIT_API_SECRET`
   `firebase functions:secrets:set LIVEKIT_URL`
4. Deploy backend functions with `cd functions && npm install && npm run build`,
   then from the repository root run `firebase deploy --only functions`.
5. The mobile app must call the authenticated callable functions `createRoom`,
   `createRoomToken` and `closeRoom`. Never put the LiveKit API secret in Flutter,
   GitHub Actions, or the mobile application.

Room documents use `rooms/{roomId}` with `hostUid`, `title`, `status` and
`speakers`. The host receives publish permission; listeners receive subscribe-only
tokens unless a trusted server operation adds them to the speakers list.

## 3. Important items not yet wired into the Flutter screens

- FlutterFire initialization and generated platform configuration.
- UI for creating, listing, joining and leaving rooms, plus LiveKit connection,
  microphone permissions and speaker-seat moderation.
- User profile editing and image upload with Storage rules.
- Server-authorized administration, role changes, customer-service badge and audit log.
- Agency hierarchy and commission ledger.
- Gifts, coin purchases, withdrawals and provider webhooks.
- Content moderation, reporting and account suspension.

Payment providers, payouts, tax/KYC rules and supported countries must be selected
and approved before real-money balances or withdrawals can be enabled. Do not store
or credit wallet balances from the client app. Production money movement must be
implemented with server-verified provider webhooks and immutable transaction records.

## 4. Build status

A successful Flutter APK build only proves that the Flutter project compiles. It does
not prove Firebase credentials, LiveKit connectivity, payment processing or production
security. Test with Firebase emulators and test accounts before public release.
