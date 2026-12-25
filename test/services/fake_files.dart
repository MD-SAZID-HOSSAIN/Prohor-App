import 'dart:async';

import 'package:prayer_app/services/backup_files.dart';

/// Stands in for Android's save and open windows.
class FakeFiles implements BackupFiles {
  /// What was saved, by file name, and the password it was locked with.
  final saved = <String, String>{};
  final passwords = <String, String?>{};

  /// What the next open returns. Null means the user cancelled.
  String? toOpen;

  /// Set to make [toOpen] a locked file.
  String? lockedWith;
  bool cancelSave = false;

  /// Set to keep a save waiting, as a slow one does.
  Completer<bool>? hold;

  @override
  Future<bool> save(String name, String content, {String? password}) async {
    if (cancelSave) return false;
    saved[name] = content;
    passwords[name] = password;
    return hold?.future ?? Future.value(true);
  }

  @override
  Future<String?> open() async {
    if (lockedWith != null) throw const LockedBackup();
    return toOpen;
  }

  @override
  Future<String> unlock(String password) async {
    if (password != lockedWith) throw const WrongPassword();
    return toOpen!;
  }
}
