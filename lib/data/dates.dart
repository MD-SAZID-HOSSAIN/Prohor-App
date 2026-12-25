/// The one timestamp format stored in the database: local time, ISO 8601.
/// Stored strings are compared as text, so never mix in another format.
String isoLocal(DateTime time) => time.toLocal().toIso8601String();

/// 'YYYY-MM-DD' for the local date of [day]; the key of prayer_log.
String dateKey(DateTime day) => isoLocal(day).substring(0, 10);
