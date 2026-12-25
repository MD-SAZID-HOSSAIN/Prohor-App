package com.sazid.prayer_app;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.OutputStream;

/**
 * The backup waiting to be written. Android may close the app while the save window is open, so it
 * is kept in a file in the app's own cache, which no other app can read, and not in memory.
 */
public final class PendingExport {
  private final File file;

  public PendingExport(File cacheDir) {
    file = new File(cacheDir, "pending-export");
  }

  public void keep(byte[] content) throws IOException {
    try (FileOutputStream out = new FileOutputStream(file)) {
      out.write(content);
    }
  }

  /** Writes what is waiting to the stream and forgets it. False if nothing is. */
  public boolean writeTo(OutputStream out) throws IOException {
    if (!file.exists()) return false;
    try (FileInputStream in = new FileInputStream(file)) {
      byte[] buffer = new byte[8192];
      int count;
      while ((count = in.read(buffer)) > 0) out.write(buffer, 0, count);
    }
    discard();
    return true;
  }

  public void discard() {
    file.delete();
  }
}
