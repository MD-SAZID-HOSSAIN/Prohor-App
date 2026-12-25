import 'package:flutter_test/flutter_test.dart';

import 'java_check.dart';

/// Keeps what it is given, or writes out what was kept, one step a run: two
/// runs are the app being closed and opened again.
const check = '''
import com.sazid.prayer_app.PendingExport;
import java.io.ByteArrayOutputStream;
import java.io.File;

public class Check {
  public static void main(String[] a) throws Exception {
    PendingExport pending = new PendingExport(new File(a[1]));
    if (a[0].equals("keep")) {
      pending.keep(a[2].getBytes("UTF-8"));
      return;
    }
    ByteArrayOutputStream out = new ByteArrayOutputStream();
    System.out.println(pending.writeTo(out));
    System.out.println(out.toString("UTF-8"));
  }
}
''';

void main() {
  test(
    'a backup still gets written after the app was closed',
    skip: noJdk,
    () async {
      final java = await JavaCheck.compile(['PendingExport'], check);
      final cache = java.dir.path;

      await java.run(['keep', cache, 'the backup']);

      expect(await java.run(['write', cache]), ['true', 'the backup']);
      // It is not left lying about once written.
      expect((await java.run(['write', cache])).first, 'false');
    },
  );
}
