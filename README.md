# Lost & Found Polines

A Flutter app for reporting and recovering lost belongings at Politeknik Negeri Semarang (Polines). A student who finds an item can post a photo and campus location. Its owner can search reports, submit a claim and coordinate the handover without posting contact details in the report.

## From report to handover

1. **Report an item.** Choose lost or found, attach a photo and select a location on the campus map. The form supports camera capture and gallery uploads.
2. **Find a match.** Browse recent reports or narrow a paginated search with filters. Open the report to check the description and location.
3. **Track a claim.** Submit a claim and follow its status in My Claims. Review incoming claims from your own reports.
4. **Coordinate collection.** Exchange messages and photos in chat. Typing indicators, read receipts and push notifications help both people follow up.

## How the client works

[App startup](lib/main.dart) initializes mobile Firebase services and wires application state with Provider. [Screens](lib/screens) use [Dart models](lib/models) and a shared [Dio client](lib/api/api_client.dart) to communicate with the Laravel REST API. The client uses secure storage for authentication tokens.

For chat, the API supplies message history. [ChatService](lib/services/chat_service.dart) subscribes to Pusher events for new messages and read receipts. [MessageStore](lib/services/message_store.dart) reconciles messages for the conversation view. [Notification routing](lib/services/notification_router.dart) handles navigation from Firebase Cloud Messaging.

The map uses `flutter_map` and `latlong2`. Camera, gallery and location access depend on device permissions.

The [companion Laravel backend](https://github.com/Davinciz/lostfound-polines-backend) contains the API and administration interface. Follow its setup guide to run a development server.

## Get the source

```sh
git clone https://github.com/Davinciz/lostfound-polines-mobile.git
cd lostfound-polines-mobile
```

## Source-only portfolio edition

This standalone snapshot excludes the development history and private configuration. It uses original placeholder graphics in place of project branding. Test contacts are synthetic and must not be contacted. The default API address is deliberately non-routable.

Before testing or building, supply authorized static Plus Jakarta Sans fonts in `assets/images/google_fonts/`. Use `PlusJakartaSans-Regular.ttf`, `PlusJakartaSans-Medium.ttf`, `PlusJakartaSans-SemiBold.ttf` and `PlusJakartaSans-Bold.ttf`. Keep the copyright and license notices that accompany your copies. The font files and original artwork are excluded from this distribution.

## Run on Android

You need Flutter with Dart compatible with `^3.13.2`, the Android SDK, an emulator or device, and a development instance of the matching Laravel API. See [pubspec.yaml](pubspec.yaml) for package constraints.

1. Run `flutter doctor` and `flutter pub get` at the repository root.
2. Register the Android application ID from [the app build file](android/app/build.gradle.kts) in a development Firebase project. Place its configuration at `android/app/google-services.json`. Configure Google sign-in with the signing fingerprint of your development build and the corresponding web OAuth client ID.
3. Copy [the example settings](dart_defines.example.json) to `dart_defines.local.json`. Replace the values with your own development settings. The following values are illustrative.

```json
{
  "API_BASE_URL": "https://campus.example.invalid/api",
  "GOOGLE_SERVER_CLIENT_ID": "YOUR_WEB_OAUTH_CLIENT_ID",
  "PUSHER_APP_KEY": "YOUR_PUBLIC_PUSHER_KEY",
  "PUSHER_CLUSTER": "YOUR_PUSHER_CLUSTER"
}
```

4. Use an API address reachable from the device. For an Android Studio emulator, `10.0.2.2` points to the host computer. Include the API path and use HTTPS with a trusted certificate. Match the Pusher key and cluster to the backend for live chat.
5. Run `flutter run --dart-define-from-file=dart_defines.local.json`. Rebuild after changing compile-time settings.

Dart defines are visible in compiled apps. Keep server secrets, service account keys and signing passwords out of them. Keep local Firebase configuration, keystores and `android/key.properties` out of Git. The Gradle fallback to debug signing is for local checks only.

## Verification

After installing dependencies, run the analyzer and the Flutter test suite from the repository root.

```sh
flutter analyze
flutter test
```

For a focused check of models, report filters and chat behavior, run `flutter test test/models_test.dart test/report_filters_test.dart test/chat_service_test.dart`. Verify Google sign-in, camera permissions, live messaging and notification delivery separately on a configured device with test accounts.

## Credits

Built by the Lost & Found Polines project team at Politeknik Negeri Semarang. Daniel Geovani contributed to the Flutter API client, claim details and chat screens. The project also relies on the team's work on the Laravel backend, administration interface, design, testing and documentation.
