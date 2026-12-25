import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Where the app's own Java is; the parts that run without Flutter.
const javaDir = 'android/app/src/main/java/com/sazid/prayer_app';

/// A JDK tool from JAVA_HOME or the one this project is built with.
String? _jdk(String tool) {
  final homes = [?Platform.environment['JAVA_HOME'], 'C:/Android/jdk-17'];
  return [
    for (final home in homes) ...['$home/bin/$tool.exe', '$home/bin/$tool'],
  ].where((path) => File(path).existsSync()).firstOrNull;
}

/// Why the Java tests cannot run here, if they cannot.
final String? noJdk = _jdk('javac') == null
    ? 'No JDK found to compile the Java'
    : null;

/// Classes of the app compiled with a small program, `Check`, to drive them.
class JavaCheck {
  JavaCheck._(this.dir);

  /// A temporary folder, also free for the program to use.
  final Directory dir;

  static Future<JavaCheck> compile(List<String> classes, String check) async {
    final dir = await Directory.systemTemp.createTemp('java_check');
    addTearDown(() => dir.delete(recursive: true));
    final program = File('${dir.path}/Check.java');
    await program.writeAsString(check);
    final compiled = await Process.run(_jdk('javac')!, [
      '-d',
      dir.path,
      for (final name in classes) '$javaDir/$name.java',
      program.path,
    ]);
    expect(compiled.exitCode, 0, reason: '${compiled.stderr}');
    return JavaCheck._(dir);
  }

  /// The lines printed by one run.
  Future<List<String>> run(List<String> arguments) async {
    final run = await Process.run(_jdk('java')!, [
      '-cp',
      dir.path,
      'Check',
      ...arguments,
    ]);
    expect(run.exitCode, 0, reason: '${run.stderr}');
    return '${run.stdout}'.trim().split('\n').map((l) => l.trim()).toList();
  }
}
