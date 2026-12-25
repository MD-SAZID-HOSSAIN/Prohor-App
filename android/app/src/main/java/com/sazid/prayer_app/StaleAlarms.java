package com.sazid.prayer_app;

import java.time.LocalDateTime;
import java.time.ZoneId;

/** Decides which saved alarms are too old to set again after a restart. */
public final class StaleAlarms {
  /** A prayer this late is still worth hearing. */
  private static final long GRACE_MILLIS = 10 * 60 * 1000;

  private StaleAlarms() {}

  /**
   * Only a one-off prayer alarm can be stale: a missed reminder should still show, and a repeating
   * one carries on. The channels are the app's adhan and silent prayer ones.
   */
  public static boolean isStale(
      String channelId, boolean repeats, String localTime, String zone, long nowMillis) {
    if (repeats) return false;
    if (!"adhan_v2".equals(channelId) && !"prayer_silent_v1".equals(channelId)) return false;
    try {
      long due =
          LocalDateTime.parse(localTime).atZone(ZoneId.of(zone)).toInstant().toEpochMilli();
      return due < nowMillis - GRACE_MILLIS;
    } catch (RuntimeException unreadable) {
      return false;
    }
  }
}
