# SauriMart Rider

Flutter rider app targeting Android, iOS, and Windows. This first slice contains the branded splash screen and rider welcome screen. The welcome actions open the corresponding account entry screens.

## Run

From the project root, run `flutter pub get` and choose a target.

- Windows desktop preview: `flutter run -d windows`. The runner opens at a portrait size so you can inspect the mobile layout.
- Android: connect an Android device or start an emulator, then run `flutter devices` and `flutter run -d DEVICE_ID`.
- iOS: open the project on a Mac with Xcode, start an iOS simulator, and run `flutter run -d DEVICE_ID`.

## Permissions

Camera access is used for identity and vehicle document capture. Location is requested when a rider goes online; background access must be enabled in system settings. The rider can go offline to stop location sharing. Background operation depends on operating system restrictions and is not guaranteed after a force-stop or process termination.

Rider account access, profile, wallet, delivery offers and history, reviews, referrals, support tickets, identity evidence, delivery progress, and location use the delivery service at `https://delivery.saurimart.com`; override the endpoint for development with `--dart-define=DELIVERY_API_URL=https://example.com`. Vehicle management, payout setup, and notification settings still require integration. Identity evidence alone does not complete onboarding: the service also requires vehicle evidence before review.
