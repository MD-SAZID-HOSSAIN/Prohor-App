<div align="center">

<img src="docs/images/icon.png" width="112" alt="Prohor app icon">

# Prohor (প্রহর)

**Your day, around your prayers.**<br>
Prayer times with adhan, tasks, reminders and expenses in one offline Android app.

<a href="https://github.com/MD-SAZID-HOSSAIN/Prohor-App/releases/latest/download/Prohor.apk">
  <img src="docs/images/download.svg" alt="Download APK" width="260">
</a>

<br>

![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20Noncommercial-0E5C4A)
![Android 7.0 or newer](https://img.shields.io/badge/Android-7.0%2B-0E5C4A)
![No internet needed](https://img.shields.io/badge/internet-not%20needed-0E5C4A)

<br>

<img src="docs/images/screen-home.png" width="19%" alt="Home: the next prayer and today's five">
<img src="docs/images/screen-tasks.png" width="19%" alt="Tasks grouped by when they are due">
<img src="docs/images/screen-reminders.png" width="19%" alt="Reminders placed between the prayers">
<img src="docs/images/screen-expenses.png" width="19%" alt="A month of spending with its budget">
<img src="docs/images/screen-add.png" width="19%" alt="Adding an expense with the built-in keys">

</div>

---

## Contents

[Features](#features) · [Built with](#built-with) · [How it works](#how-it-works) · [Install](#install) ·
[Privacy](#privacy-and-permissions) · [Backup](#backup) ·
[Build from source](#build-from-source) · [Licence](#licence)

## Features

| | | |
|:---:|---|---|
| <img src="docs/images/icons/prayer.png" width="28" alt=""> | **Prayer times** | The 64 districts of Bangladesh, or your own latitude and longitude. Choice of calculation method, Hanafi or Shafi Asr, and minute adjustments for each prayer. |
| <img src="docs/images/icons/adhan.png" width="28" alt=""> | **Adhan** | Plays at each prayer with the app closed and is set again after a restart. It can be switched to a silent message. |
| <img src="docs/images/icons/tasks.png" width="28" alt=""> | **Tasks** | For today, tomorrow, this week, this month, a later month, a date, or no date. Descriptions, overdue marks and one-line quick add. |
| <img src="docs/images/icons/reminders.png" width="28" alt=""> | **Reminders** | Once, daily or weekly. Today's reminders are shown between the five prayers, with quick times such as "After Asr". |
| <img src="docs/images/icons/expenses.png" width="28" alt=""> | **Expenses** | Fast entry, categories and quantity, a monthly budget with what is left per day, a 7-day chart and a breakdown. |
| <img src="docs/images/icons/events.png" width="28" alt=""> | **Events** | A trip, a wedding or a single day with its own budget, added to the month only if you choose. |
| <img src="docs/images/icons/backup.png" width="28" alt=""> | **Backup** | Save everything to a file, with an optional password, and bring it back on another phone. |
| <img src="docs/images/icons/offline.png" width="28" alt=""> | **Private** | Works with no internet. No account, no ads, no tracking. |

You can also tick each prayer as prayed or missed, correct earlier days, and see
your history by month.

## Built with

| Language | Used for |
|---|---|
| **Dart** (Flutter) | The app itself: screens, rules and storage |
| **Kotlin** | Android parts: the file window and the restart receiver |
| **Java** | Backup encryption, pending exports and missed-alarm checks |

**Database:** SQLite, through `sqflite`.<br>
**Main libraries:** `provider`, `adhan_dart`, `flutter_local_notifications`
and `timezone`.

## How it works

```mermaid
flowchart LR
    UI["Screens<br/>Home, Prayers, Tasks,<br/>Reminders, Expenses"] --> State["App state"]
    State --> DB[("Database<br/>on the phone")]
    State --> Settings[("Settings<br/>on the phone")]
    Settings --> Planner["Alarm planner<br/>next 30 days"]
    DB --> Planner
    Planner --> Android["Android alarms<br/>and notifications"]
    Boot["After a restart:<br/>drop missed prayers"] --> Android
```

1. **You say where you are.** Prayer times are calculated on the phone with the
   [`adhan_dart`](https://pub.dev/packages/adhan_dart) library.
2. **Alarms are set 30 days ahead** and renewed every time you open the app. It
   asks you to open it before they run out.
3. **After a restart** the alarms are set again. A prayer missed by more than
   10 minutes while the phone was off stays silent.
4. **Your records stay on the phone**, in an SQLite database. Nothing is sent
   anywhere.

## Install

1. Press **Download APK** above, or pick a version under
   [Releases](https://github.com/MD-SAZID-HOSSAIN/Prohor-App/releases).
2. Open the file on your phone. Android asks you to allow installing from that
   app.
3. Open Prohor, choose your district, press **Save**, and allow notifications
   and the battery request.
4. Turn your **alarm volume** up, then use **Settings → Test adhan in 2
   minutes** with the app closed.

**Xiaomi and Redmi phones** also need these, once after each fresh install:

- **Autostart** on (Security app → Manage apps → Permissions → Autostart)
- App info → **Battery saver** → **No restrictions**

> [!IMPORTANT]
> Prayer times are calculated, not taken from an official timetable. For one week
> in December they were within 2 minutes of a published Dhaka timetable. Please
> check them against your local mosque, and **do not use the app's Fajr time as
> the end of sehri**. The app has been used mainly on a Redmi Note 10 with
> Android 13.

## Privacy and permissions

The app has **no internet permission**, and asks for no location, contacts,
storage or camera access. Android's cloud backup is switched off for it.

| Permission | Why it is needed |
|---|---|
| Notifications | To show the adhan and your reminders |
| Exact alarms | To ring on time |
| Run at start-up | To set the alarms again after a restart |
| Ignore battery optimisation | So the phone does not delay the adhan |
| Vibrate | For notifications |

## Backup

**Settings → Export** (the gear on Home) saves prayer marks, tasks, reminders,
expenses, events and budgets as one file. **Import** adds them back without
removing what is already there. Location and calculation settings are not
included.

Without a password the file is plain text that anyone can read. With a password
it is encrypted (AES-256). **A forgotten password cannot be recovered.**

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable, with
Dart 3.14 or newer), the Android SDK and JDK 17.

```bash
git clone https://github.com/MD-SAZID-HOSSAIN/Prohor-App.git
cd Prohor-App
flutter pub get
flutter test
flutter build apk --debug
```

A release build is signed with **your own** key. Create one, then describe it in
`android/key.properties`, which git ignores:

```properties
storeFile=C:/path/to/your-keystore.jks
storePassword=your-password
keyAlias=upload
keyPassword=your-password
```

```bash
flutter build apk --release
```

Keep two copies of the key and its password. Without them an installed app
cannot be updated.

### Project layout

```text
lib/
  data/       database, repositories, money and date rules
  services/   prayer times, alarm planning, backup files
  screens/    one file for each screen
  widgets/    parts shared between screens
android/      native code: file window, start-up receiver, backup password
test/         unit and screen tests
```

## Licence

Copyright © 2026 MD Sazid Hossain.

Prohor is source available under the
[PolyForm Noncommercial License 1.0.0](LICENSE.md).

- **You may** use, study, change and share it for any non-commercial purpose.
  Personal use, and use by charities, schools and public bodies, counts.
- **You may not** sell it or use it commercially.
- **If you share it, or a changed version,** include the licence and this line:

```text
Required Notice: Copyright (c) 2026 MD Sazid Hossain
```

It comes with no warranty. For commercial use, ask the author first.

The name **Prohor**, the app icon and the sound files are not covered by this
licence. See [third-party notices](THIRD-PARTY-NOTICES.md).

---

<div align="center">
Found a problem or have an idea?
<a href="https://github.com/MD-SAZID-HOSSAIN/Prohor-App/issues">Open an issue</a>.
</div>
