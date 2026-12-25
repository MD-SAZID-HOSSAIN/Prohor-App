import 'package:flutter/services.dart';

/// Lets the user choose where a backup is saved and which one is read.
abstract interface class BackupFiles {
  /// False if the user cancelled.
  Future<bool> save(String name, String content);

  /// The text of the chosen file, or null if the user cancelled.
  Future<String?> open();
}

/// Android's own save and open windows, handled in MainActivity. They need no
/// permission: the app only ever sees the file the user picks.
class AndroidBackupFiles implements BackupFiles {
  const AndroidBackupFiles();

  static const _channel = MethodChannel('com.sazid.prayer_app/files');

  @override
  Future<bool> save(String name, String content) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': name,
        'content': content,
      }) ??
      false;

  @override
  Future<String?> open() => _channel.invokeMethod<String>('open');
}
