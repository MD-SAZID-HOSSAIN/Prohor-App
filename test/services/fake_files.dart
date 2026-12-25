import 'package:prayer_app/services/backup_files.dart';

/// Stands in for Android's save and open windows.
class FakeFiles implements BackupFiles {
  /// What was saved, by file name.
  final saved = <String, String>{};

  /// What the next open returns. Null means the user cancelled.
  String? toOpen;
  bool cancelSave = false;

  @override
  Future<bool> save(String name, String content) async {
    if (cancelSave) return false;
    saved[name] = content;
    return true;
  }

  @override
  Future<String?> open() async => toOpen;
}
