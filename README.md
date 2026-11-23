# SauriMart Rider

Flutter rider app targeting Android, iOS, and Windows. This first slice contains the branded splash screen and rider welcome screen. The welcome actions open the corresponding account entry screens.

## Run

From the project root, run `flutter pub get` and choose a target.

- Windows desktop preview: `flutter run -d windows`. The runner opens at a portrait size so you can inspect the mobile layout.
- Android: connect an Android device or start an emulator, then run `flutter devices` and `flutter run -d DEVICE_ID`.
- iOS: open the project on a Mac with Xcode, start an iOS simulator, and run `flutter run -d DEVICE_ID`.

## Permissions

Onboarding and account entry require zero runtime permissions. Android's debug and profile manifests retain the Flutter tooling internet permission. The main manifest and iOS configuration declare no feature permissions for this slice.

Scope future permissions to the actions that use them. Evaluate foreground location for an active rider workflow, camera access for verification, and notifications for delivery alerts when those features are designed. Ask at the point of use and support denied access. Review any background location requirement independently before adding it.

Account authentication and bidding require SauriMart platform integration. The current account entry screens show that connection status.
