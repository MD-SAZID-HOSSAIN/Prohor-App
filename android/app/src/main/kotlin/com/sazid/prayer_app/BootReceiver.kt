package com.sazid.prayer_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray

/**
 * After a restart the notification plugin sets every saved alarm again, and
 * Android rings a past one at once. Missed prayers are taken out first.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            dropMissedPrayers(context)
        } catch (e: Exception) {
            Log.w(TAG, "Could not check the saved alarms", e)
        }
        ScheduledNotificationBootReceiver().onReceive(context, intent)
    }

    /** Reads the plugin's own store (version 23.2.0), which is pinned. */
    private fun dropMissedPrayers(context: Context) {
        val store = context.getSharedPreferences(SAVED, Context.MODE_PRIVATE)
        val saved = JSONArray(store.getString(SAVED, null) ?: return)
        val kept = JSONArray()
        val now = System.currentTimeMillis()
        for (i in 0 until saved.length()) {
            val alarm = saved.getJSONObject(i)
            val repeats = alarm.has("matchDateTimeComponents") ||
                alarm.has("repeatInterval") ||
                alarm.has("repeatIntervalMilliseconds")
            val stale = StaleAlarms.isStale(
                alarm.optString("channelId"),
                repeats,
                alarm.optString("scheduledDateTime"),
                alarm.optString("timeZoneName"),
                now,
            )
            if (!stale) kept.put(alarm)
        }
        Log.i(TAG, "Start-up: kept ${kept.length()} of ${saved.length()} alarms")
        if (kept.length() < saved.length()) {
            store.edit().putString(SAVED, kept.toString()).commit()
        }
    }

    private companion object {
        const val TAG = "Prohor"

        /** The plugin uses this name for both the file and the entry. */
        const val SAVED = "scheduled_notifications"
    }
}
