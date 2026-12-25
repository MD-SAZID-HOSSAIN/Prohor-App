import 'package:flutter_test/flutter_test.dart';

import 'java_check.dart';

const check = '''
import com.sazid.prayer_app.BackupCipher;
import java.security.GeneralSecurityException;
import java.util.Arrays;

public class Check {
  static String open(byte[] file, String password) {
    try {
      return new String(BackupCipher.unlock(file, password.toCharArray()), "UTF-8");
    } catch (GeneralSecurityException refused) {
      return "refused";
    } catch (Exception other) {
      throw new RuntimeException(other);
    }
  }

  public static void main(String[] a) throws Exception {
    byte[] plain = "{\\"app\\":\\"prayer_app\\",\\"note\\":\\"medicine\\"}".getBytes("UTF-8");
    byte[] locked = BackupCipher.lock(plain, "sehri 5:17".toCharArray());
    byte[] again = BackupCipher.lock(plain, "sehri 5:17".toCharArray());
    System.out.println(BackupCipher.isLocked(locked));
    System.out.println(BackupCipher.isLocked(plain));
    System.out.println(new String(locked, "ISO-8859-1").contains("medicine"));
    System.out.println(Arrays.equals(locked, again));
    System.out.println(open(locked, "sehri 5:17"));
    System.out.println(open(locked, "sehri 5:18"));
    locked[locked.length - 1] ^= 1;
    System.out.println(open(locked, "sehri 5:17"));
  }
}
''';

/// Compares the app's own key stretching, for phones without it built in,
/// with Java's.
const keyCheck = r'''
import com.sazid.prayer_app.BackupCipher;
import java.util.Arrays;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

public class Check {
  public static void main(String[] a) throws Exception {
    byte[] salt = "0123456789abcdef".getBytes("UTF-8");
    String[] passwords = {"a", "sehri 5:17", "\u09b8\u09c7\u09b9\u09b0\u09bf"};
    for (String password : passwords) {
      PBEKeySpec spec = new PBEKeySpec(password.toCharArray(), salt, 1000, 256);
      byte[] builtIn = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
          .generateSecret(spec).getEncoded();
      System.out.println(Arrays.equals(
          builtIn, BackupCipher.pbkdf2(password.toCharArray(), salt, 1000)));
    }
  }
}
''';

void main() {
  test(
    'a locked backup opens only with its password, unchanged',
    skip: noJdk,
    () async {
      final java = await JavaCheck.compile(['BackupCipher'], check);

      expect(await java.run([]), [
        'true',
        'false',
        // The words are not readable, and no two files look alike.
        'false',
        'false',
        '{"app":"prayer_app","note":"medicine"}',
        'refused',
        'refused',
      ]);
    },
  );

  test(
    'the key made on Android 7 is the one newer phones make',
    skip: noJdk,
    () async {
      final java = await JavaCheck.compile(['BackupCipher'], keyCheck);

      expect(await java.run([]), ['true', 'true', 'true']);
    },
  );
}
