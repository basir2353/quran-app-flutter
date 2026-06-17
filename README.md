# Quran App

A Quran mobile application with an offline-first approach. Built with Flutter, it includes features such as reading the Quran, duas, prayer times, adhan notifications, and more.

## Prerequisites

- **Flutter SDK** (3.8.0 or higher)
  - Install from [flutter.dev](https://docs.flutter.dev/get-started/install)
  - Verify: `flutter doctor`

- **Android Studio** (for Android) and/or **Xcode** (for iOS on macOS)

## How to Run the App

### 1. Navigate to the project

```bash
cd /Users/apple/Documents/GitHub/Quran-app/quran_app_new-main
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Generate code (required for Riverpod, Injectable, JSON serialization)

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 4. Run the app

**On a connected device or emulator:**

```bash
flutter run
```

**On a specific device:**

```bash
# List devices
flutter devices

# Run on a chosen device (use the device ID from the list)
flutter run -d <device_id>
```

**Examples:**

- Android emulator: `flutter run -d emulator-5554`
- iOS Simulator: `flutter run -d "iPhone 16"`
- Chrome (web): `flutter run -d chrome`

### 5. Build release (optional)

**Android APK:**

```bash
flutter build apk
```

**iOS (macOS only):**

```bash
flutter build ios
```

**App Bundle (for Play Store):**

```bash
flutter build appbundle
```

## Project structure

- `lib/` – main app code (features, config, core, presentation)
- `assets/` – JSON, images, fonts, audio, and data files
- `lib/config/injection.dart` – dependency injection (GetIt + Injectable)
- `lib/config/router.dart` – app routing (GoRouter)

## Troubleshooting

- **Code generation errors:** Run `dart run build_runner build --delete-conflicting-outputs` again.
- **Missing assets:** Ensure all asset folders exist under `assets/` as listed in `pubspec.yaml`.
- **Flutter issues:** Run `flutter clean` then `flutter pub get` and try again.
- **Device not found:** Start an emulator/simulator or connect a physical device, then run `flutter devices`.
- **Gradle stuck / "Running Gradle task 'assembleDebug'..." never finishes:** Gradle needs to download Android/Maven dependencies; connection resets to Maven Central can cause this. Run the app from your **local terminal** (Terminal.app or iTerm), not from an IDE runner:
  1. Start the Android emulator: `flutter emulators --launch Medium_Phone_API_36.1` (or your AVD name from `flutter emulators`).
  2. In the project folder: `flutter run -d emulator-5554`.
  The first build can take 5–15 minutes while Gradle downloads dependencies.
