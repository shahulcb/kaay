<p align="center">
  <img src="assets/logo.png" width="160" alt="Kaay logo: a green money bag">
</p>

<h1 align="center">കായ് (Kaay)</h1>

<p align="center">An offline Android app for tracking EMIs, bank accounts, money lent or borrowed, and vehicle services.</p>

## Features

**EMIs**
- Due dates, progress and remaining amount
- Mark as paid, with undo and payment history

**Bank accounts**
- Link EMIs to the account they are debited from
- Warning when the entered balance is less than what is still due this month

**Lending and borrowing**
- Part or full repayments, with an optional return date and note
- One entry per person with the net balance
- Name suggestions from earlier entries

**Vehicles**
- Bikes, cars and others, with registration details and odometer
- Service items such as oil change or chain and sprocket, repeating by distance, months or both
- Due dates estimated from your odometer readings
- Service history with cost and workshop

**Reminders**
- 7, 3 or 1 days before and on the due date, at a time you choose
- Daily overdue alerts for 14 days
- "Keep money in your bank" alerts before EMI debits
- Collect and pay-back reminders for loans with a return date
- Service alerts before and on the due date, then weekly until logged
- Prompts to update the odometer

**Also**
- History of payments and loans, with filters
- App lock using fingerprint, face or screen lock
- Backup and restore to a JSON file
- Light and dark mode
- In-app updates from this repository's releases

## Privacy

Data is stored on the phone. There is no account or server, and the app does not connect to your bank or read SMS. It only asks for the last four digits of an account number.

The app goes online only to ask GitHub for the latest release (once a day, or when you tap **Check for updates**) and to download it. None of your data is sent.

Backup files are **not encrypted**, so keep them somewhere private.

## Build

You need Flutter (developed with 3.47), the Android SDK and JDK 17.

```sh
flutter pub get
flutter test
flutter build apk --release                  # one APK for all devices
flutter build apk --release --split-per-abi  # smaller APK per CPU type
```

The APKs are written to `build/app/outputs/flutter-apk/`.

Local release builds are signed with the debug key of the machine that builds them. That is fine for personal use, but a proper signing key is needed before publishing to the Play Store. An APK built on another computer will not install over an existing one, so back up your data before switching.

## Releasing an update

1. Raise `version` in `pubspec.yaml`, both the name and the build number (for example `1.2.0+3`), then commit and push.
2. Tag it with what changed and push the tag:

   ```sh
   git tag -a v1.2.0 -m "What is new in this version"
   git push origin v1.2.0
   ```

GitHub Actions tests, builds and signs the APK, then publishes it as a release. Installed apps offer it on their next check. Published APKs are for 64-bit ARM phones.

This needs a repository secret named `KEYSTORE_BASE64`: the signing keystore, base64 encoded. Never commit the keystore, and keep a private backup. If it is lost, installed apps can no longer be updated.

## Limitations

- Android may deliver a reminder up to an hour late, or later with battery saving. Setting the app's battery use to "Unrestricted" can help.
- Reminders are scheduled ahead of time (EMIs about three months). Open the app now and then to refresh them.
- Amounts are in Indian rupees (₹).

## Project layout

| Path | Contents |
|---|---|
| `lib/models.dart` | Accounts, EMIs, loans and history |
| `lib/vehicle.dart` | Vehicles, service items and when they fall due |
| `lib/reminders.dart` | Decides which reminders to schedule |
| `lib/notifications.dart` | Android notifications |
| `lib/store.dart` | SQLite storage, settings, backup |
| `lib/ui.dart` | Theme, shared widgets and animations |
| `lib/screens/` | App screens |
| `test/` | Tests for dates, reminders, loans and amount entry |
