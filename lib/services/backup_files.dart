import 'package:flutter/services.dart';

/// Lets the user choose where a backup is saved and which one is read.
abstract interface class BackupFiles {
  /// With a [password] the file is locked with it. False if the user
  /// cancelled.
  Future<bool> save(String name, String content, {String? password});

  /// The text of the chosen file, or null if the user cancelled. Throws
  /// [LockedBackup] if it has a password.
  Future<String?> open();

  /// The text of the locked file just chosen. Throws [WrongPassword].
  Future<String> unlock(String password);
}

/// The chosen file needs its password.
class LockedBackup implements Exception {
  const LockedBackup();
}

class WrongPassword implements Exception {
  const WrongPassword();
}

/// Android's own save and open windows, handled in MainActivity. They need no
/// permission: the app only ever sees the file the user picks.
class AndroidBackupFiles implements BackupFiles {
  const AndroidBackupFiles();

  static const _channel = MethodChannel('com.sazid.prayer_app/files');

  @override
  Future<bool> save(String name, String content, {String? password}) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': name,
        'content': content,
        'password': password,
      }) ??
      false;

  @override
  Future<String> unlock(String password) async {
    try {
      final text = await _channel.invokeMethod<String>('unlock', {
        'password': password,
      });
      return text!;
    } on PlatformException catch (error) {
      if (error.code == 'password') throw const WrongPassword();
      rethrow;
    }
  }

  @override
  Future<String?> open() async {
    try {
      return await _channel.invokeMethod<String>('open');
    } on PlatformException catch (error) {
      if (error.code == 'locked') throw const LockedBackup();
      rethrow;
    }
  }
}
