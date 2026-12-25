package com.sazid.prayer_app;

import java.nio.ByteBuffer;
import java.nio.CharBuffer;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.Mac;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;

/**
 * Locks a backup with a password, using only what Android has built in: AES-256 in GCM mode, the key
 * stretched from the password with PBKDF2. A locked file is the mark below, a salt, a nonce and the
 * sealed text.
 */
public final class BackupCipher {
  private static final byte[] MARK = "PROHOR-LOCKED-1\n".getBytes(StandardCharsets.US_ASCII);
  private static final int SALT = 16;
  private static final int NONCE = 12;
  private static final int ROUNDS = 600_000;

  private BackupCipher() {}

  public static boolean isLocked(byte[] file) {
    return file.length >= MARK.length
        && Arrays.equals(Arrays.copyOf(file, MARK.length), MARK);
  }

  public static byte[] lock(byte[] plain, char[] password) throws GeneralSecurityException {
    SecureRandom random = new SecureRandom();
    byte[] salt = new byte[SALT];
    byte[] nonce = new byte[NONCE];
    random.nextBytes(salt);
    random.nextBytes(nonce);
    byte[] sealed = cipher(Cipher.ENCRYPT_MODE, password, salt, nonce).doFinal(plain);

    byte[] file = Arrays.copyOf(MARK, MARK.length + SALT + NONCE + sealed.length);
    System.arraycopy(salt, 0, file, MARK.length, SALT);
    System.arraycopy(nonce, 0, file, MARK.length + SALT, NONCE);
    System.arraycopy(sealed, 0, file, MARK.length + SALT + NONCE, sealed.length);
    return file;
  }

  /** Throws for a wrong password, or a file that was damaged or changed. */
  public static byte[] unlock(byte[] file, char[] password) throws GeneralSecurityException {
    int start = MARK.length + SALT + NONCE;
    if (!isLocked(file) || file.length <= start) {
      throw new GeneralSecurityException("Not a locked backup");
    }
    byte[] salt = Arrays.copyOfRange(file, MARK.length, MARK.length + SALT);
    byte[] nonce = Arrays.copyOfRange(file, MARK.length + SALT, start);
    return cipher(Cipher.DECRYPT_MODE, password, salt, nonce)
        .doFinal(file, start, file.length - start);
  }

  private static byte[] stretch(char[] password, byte[] salt) throws GeneralSecurityException {
    PBEKeySpec spec = new PBEKeySpec(password, salt, ROUNDS, 256);
    try {
      return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded();
    } catch (NoSuchAlgorithmException beforeAndroid8) {
      return pbkdf2(password, salt, ROUNDS);
    } finally {
      spec.clearPassword();
    }
  }

  /**
   * PBKDF2 with HMAC-SHA256 for a key of 32 bytes, which is one block. Android 7 does not have it
   * built in; this gives the same key, so a file made there opens on newer phones and back.
   */
  public static byte[] pbkdf2(char[] password, byte[] salt, int rounds)
      throws GeneralSecurityException {
    ByteBuffer encoded = StandardCharsets.UTF_8.encode(CharBuffer.wrap(password));
    byte[] secret = Arrays.copyOf(encoded.array(), encoded.limit());
    Mac mac = Mac.getInstance("HmacSHA256");
    mac.init(new SecretKeySpec(secret, "HmacSHA256"));
    mac.update(salt);
    byte[] block = mac.doFinal(new byte[] {0, 0, 0, 1});
    byte[] key = block.clone();
    for (int round = 1; round < rounds; round++) {
      block = mac.doFinal(block);
      for (int i = 0; i < key.length; i++) key[i] ^= block[i];
    }
    return key;
  }

  private static Cipher cipher(int mode, char[] password, byte[] salt, byte[] nonce)
      throws GeneralSecurityException {
    SecretKeySpec key = new SecretKeySpec(stretch(password, salt), "AES");
    Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
    cipher.init(mode, key, new GCMParameterSpec(128, nonce));
    cipher.updateAAD(MARK);
    return cipher;
  }
}
