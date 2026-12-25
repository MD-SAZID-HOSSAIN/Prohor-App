# Prayer App

Offline prayer times, adhan, tracking, to-dos and reminders for one Android
phone. No server, account, INTERNET permission, ads or analytics.

## Build and install

Release builds are signed with your own keystore, named in
`android/key.properties`. Neither file is in git. Keep two copies of both in
separate places: without them the app cannot be updated in place.

```powershell
flutter test
```

```powershell
flutter build apk --release
```

```powershell
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

Before installing, export a backup from the old app. If the install is refused
as incompatible, do not uninstall until that export is saved.

## Backup

Android cloud backup is off. **Settings → Export** saves prayer marks, to-dos
and reminders as one plain-text JSON file, and **Import** adds them back.
Location and calculation settings are not included.

## Xiaomi and Redmi phones

Adhan and reminders need these, set once after each fresh install:

- **Autostart** on (Security app → Manage apps → Permissions → Autostart)
- App info → **Battery saver** → **No restrictions**
- Alarm volume turned up

## Third-party material

- **Adhan sound** (`android/app/src/main/res/raw/adhan.mp3`): "The Adhan -
  Muslim Call to Prayer", recited by Aaqib Azeez, CC0.
  [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3)
- **District coordinates** (`lib/data/districts.dart`):
  [bangladesh-geocode](https://github.com/nuhil/bangladesh-geocode), MIT
  License, Copyright (c) 2014 Nuhil Mehdy.
