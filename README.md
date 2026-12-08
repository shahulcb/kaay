<p align="center">
  <img src="assets/logo.png" width="160" alt="Kaay logo: a green money bag">
</p>

<h1 align="center">കായ് (Kaay)</h1>

<p align="center">An offline Android app for tracking EMIs, bank accounts, and money lent or borrowed.</p>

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

**Reminders**
- 7, 3 or 1 days before and on the due date, at a time you choose
- Daily overdue alerts for 14 days
- "Keep money in your bank" alerts before EMI debits
- Collect and pay-back reminders for loans with a return date

**Also**
- History of payments and loans, with filters
- App lock using fingerprint, face or screen lock
- Backup and restore to a JSON file
- Light and dark mode

## Privacy

Data is stored on the phone. There is no account or server, and the app does not connect to your bank or read SMS. It only asks for the last four digits of an account number.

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

Release builds are currently signed with the debug key of the machine that builds them. That is fine for personal use, but a proper signing key is needed before publishing to the Play Store. An APK built on another computer will not install over an existing one, so back up your data before switching.

## Limitations

- Android may deliver a reminder up to an hour late, or later with battery saving. Setting the app's battery use to "Unrestricted" can help.
- Reminders are scheduled ahead of time (EMIs about three months). Open the app now and then to refresh them.
- Amounts are in Indian rupees (₹).

## Project layout

| Path | Contents |
|---|---|
| `lib/models.dart` | Accounts, EMIs, loans and history |
| `lib/reminders.dart` | Decides which reminders to schedule |
| `lib/notifications.dart` | Android notifications |
| `lib/store.dart` | SQLite storage, settings, backup |
| `lib/ui.dart` | Theme, shared widgets and animations |
| `lib/screens/` | App screens |
| `test/` | Tests for dates, reminders, loans and amount entry |
