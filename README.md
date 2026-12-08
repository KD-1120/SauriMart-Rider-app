# SauriMart Rider

Flutter rider app targeting Android, iOS, and Windows. This first slice contains the branded splash screen and rider welcome screen. The welcome actions open the corresponding account entry screens.

## Run

From the project root, run `flutter pub get` and choose a target.

- Windows desktop preview: `flutter run -d windows`. The runner opens at a portrait size so you can inspect the mobile layout.
- Windows builds require `nuget.exe` for the text-to-speech plugin. Install it on PATH, or place the official executable at `.dart_tool/windows-tools/nuget.exe`. The latter is local to the project, is not committed, and must be restored after `flutter clean` removes `.dart_tool`.

Rider app configuration is managed by super-admins through delivery-service `GET` and `PATCH /admin/settings/rider-app`. The authenticated app reads `GET /rider/app-config` at startup and refreshes it periodically. The initial switches are `referrals_enabled`, `reviews_enabled` and `tickets_enabled`; each defaults to enabled. These switches control app entry points and do not replace server-side authorization.

For each of `android`, `ios` and `windows`, set `<platform>_latest_build` to the released numeric build number and `<platform>_store_url` to the HTTPS store link. For example, `{"android_latest_build": 42, "android_store_url": "https://play.google.com/store/apps/details?id=example"}`. The Account banner appears only when the installed build number is lower and a valid HTTPS link is configured. Builds and links are platform-specific; `0` or an empty link disables the banner. Set the store URL and build together after the release is available. An unavailable configuration service leaves existing features usable and retains the last configuration for the running session.
- Android: connect an Android device or start an emulator, then run `flutter devices` and `flutter run -d DEVICE_ID`.
- iOS: open the project on a Mac with Xcode, start an iOS simulator, and run `flutter run -d DEVICE_ID`.

## Permissions

Camera access is used for identity and vehicle document capture. Location is requested when a rider goes online; background access must be enabled in system settings. The rider can go offline to stop location sharing. Background operation depends on operating system restrictions and is not guaranteed after a force-stop or process termination.

Rider account access, profile, wallet, delivery offers and history, reviews, referrals, support tickets, identity evidence, delivery progress, and location use the delivery service at `https://delivery.saurimart.com`; override the endpoint for development with `--dart-define=DELIVERY_API_URL=https://example.com`. Vehicle management and payout setup still require integration. Identity evidence alone does not complete onboarding: the service also requires vehicle evidence before review.

## Notifications

Push notifications use Firebase Cloud Messaging in the `saurimart-dispatch` Firebase project, which delivery-service sends from. The app uses the published SauriMart Rider IDs registered there: Android `com.saurimart.rider` and iOS `com.saurimart.rider`. `android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist` hold their Firebase config. Without them the app still builds; pushes stay off and the notification center still loads history from `GET /rider/notifications`.

- FCM does not need SHA fingerprints. They are required for App Check, Google Sign-In and Phone Auth: add the release and upload keys' SHA-1/SHA-256 to the Android app (`keytool -list -v -keystore <keystore>`), plus the Play app signing key from Play Console › App integrity.
- iOS pushes also need an APNs authentication key uploaded under Firebase Project settings › Cloud Messaging.
- Release signing: `android/key.properties` (git-ignored) points at the upload keystore, kept outside the repo (alias `upload`). Its SHA-1/SHA-256 and the debug keystore's are registered on the Firebase Android app. Without `key.properties`, release builds fall back to the per-machine debug key. Keep the keystore and its password backed up: Play needs the same upload key for every update. When the app is first uploaded with Play App Signing, add the Play app signing key's SHA-1/SHA-256 from Play Console › App integrity to Firebase as well.

Weekly summary: every Monday from 07:00 UTC (`WEEKLY_SUMMARY_SEND_HOUR_UTC`), delivery-service sends each rider who had deliveries or earnings the previous week (Monday–Sunday, UTC) an in-app notification. A push follows when their earnings switch is on, and an email when email notifications are on and their address is verified. The job runs on the dispatch workload role, and Redis claims ensure each rider gets one summary per week (`DISABLE_WEEKLY_SUMMARY=true` turns it off). The notification opens the Weekly summary screen (`GET /rider/notifications/weekly-summary?week_start=YYYY-MM-DD`, up to 52 weeks back), which is also linked from Earnings.

Notification preferences are stored on the server (`GET`/`PATCH /rider/notifications/preferences`) and cached on the device. `email` and `sms` are enforced by delivery-service. With email on, verification and payout updates are also emailed to a verified address. With SMS on, failed payouts, verification issues that need action and security alerts are also texted. Sign-in codes and onboarding emails are always sent.

Behaviour by app state: in the foreground, the app shows its own banner, or for a delivery request a full-screen overlay with a ringtone and a countdown to the server's `expires_at`. In the background, the system shows the push. When the app is terminated, the system shows the push, and tapping it opens the app at the notification's destination. The app registers its token with `PATCH /rider/fcm-token`, refreshes it on rotation, and sends it with logout so the server stops pushing to that device.

Android channels are created by the app and named by the server (`fcm.service.ts`): `sauri_delivery_requests_v1` (delivery requests: ringtone, vibration, max importance), `sauri_mart_rider_default_v2` (everything else) and `sauri_active_delivery_v1` (ongoing active-delivery notification, a Live Update on Android 16+). A channel's sound cannot change after install, so bump the suffix in both places to change it. The delivery-request ringtone is original and generated by `dart run tool/generate_delivery_ringtone.dart`, which writes the asset, Android `res/raw` and iOS bundle copies.

## Delivery lifecycle

Accepting an offer, or opening the app with a delivery in progress, opens the active delivery screen (`lib/features/delivery_flow/`). It shows a Google map behind a sheet with the current stage, distance, timers, contact actions and one primary action:

1. **Heading to pickup:** navigate, call the store, then slide "Arrived at pickup".
2. **At pickup:** a wait timer and an order checklist. Every item must be ticked before sliding "Confirm pickup". "Can't complete" offers store reasons (not ready, closed, out of stock).
3. **Heading to customer:** navigate, call or chat with the customer (with quick replies), then slide "Arrived at drop-off". The server notifies the customer and starts the no-show timer.
4. **At drop-off:** enter the customer's 4-digit delivery code, with an optional handover photo. Wrong codes show the attempts left; a lockout shows a countdown. "Customer can't give the code?" opens the no-show flow: contact the customer (each call, text or chat is recorded), wait out the timer, then ask support to approve from a photo, or mark the delivery failed.
5. **Outcome:** delivered (with earnings and the next batch stop), problem reported, cancelled, or reassigned.

The server enforces the rules and the app mirrors them:

- Arrival, pickup and completion require the rider within `PROXIMITY_RADIUS_M` (default 150 m, plus GPS accuracy capped at 100 m) of the stop.
- Completion requires the code.
- Leaving the store never marks pickup automatically; it sends a prompt instead.
- No-show failures and overrides need arrival, a contact attempt and `CUSTOMER_WAIT_MINS` (default 10).

Client-side geofencing on location fixes speaks "approaching" and "arrived" cues using the server's thresholds (`GET /rider/delivery-config`). Dispatch approves or rejects code overrides on the Proof of Delivery page of the dispatch console.

## Maps and navigation

Maps use Google Maps through `google_navigation_flutter`'s map view (`lib/shared/widgets/sauri_map.dart`). In-app navigation uses the Google Navigation SDK (`lib/features/navigation/google_guidance_screen.dart`). It routes motorbikes as two-wheelers, continues in the background, and hands arrival back to the delivery screen. If it can't start, it offers the maps app. Google is the default navigation choice. Both in-app engines are included by default, but still require the delivery-service remote switches; SauriMart also requires its routing service. Either engine can be excluded with its `GOOGLE_NAVIGATION_ENABLED=false` or `SAURIMART_GUIDANCE_ENABLED=false` Dart define.

The keys live in `saurimart-dispatch` ("SauriMart Rider Android/iOS (Maps + Navigation)"). Each is restricted to `com.saurimart.rider` (plus the signing SHA-1s on Android) and to the Maps and Navigation SDKs. They're read from `android/secrets.properties` and `ios/Flutter/Secrets.xcconfig` (both git-ignored), or from the `GOOGLE_NAVIGATION_ANDROID_KEY` and `GOOGLE_NAVIGATION_IOS_KEY` environment variables in CI. The server must also enable Google navigation per country (`NAV_GOOGLE_ENABLED_GH` / `_NG` via `PATCH /admin/settings/navigation`).

Release APK:

```
flutter build apk --release
```
