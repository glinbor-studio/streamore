package dev.streamora.streamora

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.text.format.DateFormat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Date
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Programme reminders with the app closed: Dart hands over the whole
 * list, each entry gets a system alarm, and the alarm posts a
 * notification that opens the channel.
 *
 * Times are instants, so time zone and daylight saving changes need no
 * care. The list is kept here too, because alarms are lost on reboot.
 */
object ProgrammeReminders {
    const val EXTRA_ID = "programmeReminderId"
    private const val PREFS = "programme_reminders"
    private const val KEY_ITEMS = "items"
    private const val CHANNEL_ID = "programme_reminders"
    private const val WINDOW_MS = 10 * 60 * 1000L
    private val ACCENT = Color.rgb(0x2E, 0xA8, 0xFF)

    /** Whether the app is on screen, where it shows its own notice. */
    var appVisible = false

    fun sync(context: Context, json: String) {
        load(context).forEach { cancel(context, it.getString("id")) }
        val items = parse(json)
        save(context, items)
        items.forEach { schedule(context, it) }
    }

    /** Next notice of each waiting reminder, by id. */
    fun pending(context: Context): Map<String, Long> =
        load(context).associate { it.getString("id") to it.getLong("notifyAt") }

    /** Schedules everything again: reboot, update or new permission. */
    fun restore(context: Context) {
        val now = System.currentTimeMillis()
        val items = load(context).filter { it.getLong("end") > now }
        save(context, items)
        items.forEach { schedule(context, it) }
    }

    fun announce(context: Context, id: String) {
        // The open app announces it and drops it from the list.
        if (appVisible) return
        val items = load(context)
        val item = items.firstOrNull { it.getString("id") == id } ?: return
        val now = System.currentTimeMillis()
        // The other alarm of a notice that was already given.
        if (now < item.getLong("notifyAt")) return
        cancel(context, id)
        val start = item.getLong("start")
        if (now < start) {
            // That was the early notice: the one at the start is left.
            item.put("notifyAt", start)
            save(context, items)
            schedule(context, item)
        } else {
            save(context, items - item)
        }
        if (item.getLong("end") > now) notify(context, item)
    }

    /**
     * Exact alarms when the user allows them. Otherwise two inexact
     * ones: the window alarm is punctual while the device is in use and
     * the idle one gets through while it sleeps; the first one wins.
     */
    private fun schedule(context: Context, item: JSONObject) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val id = item.getString("id")
        val at = item.getLong("notifyAt")
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            alarms.canScheduleExactAlarms()
        ) {
            alarms.cancel(alarmIntent(context, id, 1))
            alarms.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, at, alarmIntent(context, id, 0),
            )
            return
        }
        alarms.setWindow(
            AlarmManager.RTC_WAKEUP, at, WINDOW_MS, alarmIntent(context, id, 0),
        )
        alarms.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP, at, alarmIntent(context, id, 1),
        )
    }

    private fun cancel(context: Context, id: String) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        alarms.cancel(alarmIntent(context, id, 0))
        alarms.cancel(alarmIntent(context, id, 1))
    }

    // The data URI tells the alarms apart; extras do not count.
    private fun alarmIntent(context: Context, id: String, slot: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            slot,
            Intent(context, ProgrammeReminderReceiver::class.java)
                .setData(Uri.fromParts("streamore-reminder", id, null))
                .putExtra(EXTRA_ID, id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun notify(context: Context, item: JSONObject) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val id = item.getString("id")
        val start = item.getLong("start")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Recordatorios",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply { description = "Avisos de programas de la guía" },
            )
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }
        val clock = DateFormat.getTimeFormat(context).format(Date(start))
        val text = if (start > System.currentTimeMillis()) {
            "Empieza a las $clock en ${item.getString("channel")}"
        } else {
            "Ya ha empezado en ${item.getString("channel")}"
        }
        val open = PendingIntent.getActivity(
            context,
            id.hashCode(),
            Intent(context, MainActivity::class.java)
                .setAction("dev.streamora.streamora.OPEN_REMINDER")
                // Reuse the activity that is already there: stacking a
                // second one leaves two engines and two players
                // fighting for the one stream connection.
                .setFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                .putExtra(EXTRA_ID, id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        manager.notify(
            id.hashCode(),
            builder
                .setSmallIcon(R.drawable.ic_programme_reminder)
                .setContentTitle(item.getString("title"))
                .setContentText(text)
                .setContentIntent(open)
                .setColor(ACCENT)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .build(),
        )
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun load(context: Context): List<JSONObject> =
        parse(prefs(context).getString(KEY_ITEMS, null) ?: "[]")

    private fun save(context: Context, items: List<JSONObject>) {
        prefs(context).edit().putString(KEY_ITEMS, JSONArray(items).toString()).apply()
    }

    private fun parse(json: String): List<JSONObject> = try {
        val array = JSONArray(json)
        List(array.length()) { array.getJSONObject(it) }
    } catch (e: JSONException) {
        emptyList()
    }
}

/**
 * Receives the alarms, the reboot or update that loses them, and the
 * permission that makes them exact.
 */
class ProgrammeReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
            -> ProgrammeReminders.restore(context)
            else -> intent.getStringExtra(ProgrammeReminders.EXTRA_ID)?.let {
                ProgrammeReminders.announce(context, it)
            }
        }
    }
}

/** The Dart side of the reminders, for as long as the activity lives. */
class ProgrammeReminderChannel(
    private val activity: MainActivity,
    messenger: BinaryMessenger,
) {
    private val channel =
        MethodChannel(messenger, "dev.streamora.streamora/programme_reminders")

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "sync" -> {
                    ProgrammeReminders.sync(activity, call.arguments as? String ?: "[]")
                    result.success(null)
                }
                "pending" -> result.success(ProgrammeReminders.pending(activity))
                "takeOpened" -> result.success(takeId(activity.intent))
                else -> result.notImplemented()
            }
        }
    }

    /** A notification tapped while the app was already running. */
    fun onNewIntent(intent: Intent) {
        takeId(intent)?.let { channel.invokeMethod("opened", it) }
    }

    // Reopening from recents delivers the old intent again: ignore it.
    private fun takeId(intent: Intent?): String? {
        if (intent == null) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val id = intent.getStringExtra(ProgrammeReminders.EXTRA_ID)
        intent.removeExtra(ProgrammeReminders.EXTRA_ID)
        return id
    }
}
