package com.aromemo.app

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.TimeZone
import java.util.concurrent.Executors

internal class DiaryNotifications(private val context: Context) {
    companion object {
        // 앱과 리시버의 예약 교체가 서로 끼어들지 않게 합니다.
        val worker = Executors.newSingleThreadExecutor()
        private const val TAP = "com.aromemo.app.TAP."
        private const val FIRE = "com.aromemo.app.FIRE."
        private const val PLAN = "plan"
        private const val REMINDER = "reminder"
        private const val REASK = "reask"
        private const val NEWS = "news"
        private val KINDS = listOf(REMINDER, REASK, NEWS)
        private const val REMINDER_ID = 1
        private const val NEWS_ID = 2
        private const val REASK_ID = 3

        // 예약 하나에 거는 두 알람의 요청 코드. IDLE은 절전 중에도 울리지만 최대 1시간 늦고,
        // SOON은 절전이 아닐 때 10분 안에 울립니다. 1분을 부탁하면 Android 12부터는 정확한 알람 권한이 없는
        // 앱의 폭을 10분으로 늘리되, 곧 울릴 알람은 더 짧게 잡아 줍니다.
        private const val IDLE = 0
        private const val SOON = 1
        private const val SOON_WINDOW = 60_000L

        @Volatile var visible = false

        /** 누른 알림의 예약 이름(`reask-<기록 번호>`). 우리 알림이 아니면 null. */
        fun tap(intent: Intent): String? = intent.action?.takeIf { it.startsWith(TAP) }
            ?.removePrefix(TAP)?.takeIf { key -> KINDS.any { key.startsWith("$it-") } }

        fun openSettings(context: Context): Boolean = try {
            val intent = if (Build.VERSION.SDK_INT >= 26) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            } else {
                Intent("android.settings.APP_NOTIFICATION_SETTINGS")
                    .putExtra("app_package", context.packageName)
                    .putExtra("app_uid", context.applicationInfo.uid)
            }
            try {
                context.startActivity(intent)
            } catch (_: android.content.ActivityNotFoundException) {
                context.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                        .setData(Uri.fromParts("package", context.packageName, null))
                )
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private val prefs = context.getSharedPreferences("diary_notifications", Context.MODE_PRIVATE)
    private val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    fun status(): String = when {
        Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED -> if (prefs.getBoolean("asked", false)) "denied" else "ask"
        manager.areNotificationsEnabled() -> "granted"
        else -> "denied"
    }

    /**
     * 휴대폰 설정에서 따로 꺼 둔 알림 종류. 앱 전체가 허용이어도 그 종류는 오지 않습니다.
     * 아직 예약한 적이 없어 만들지 않은 종류는 막힌 것이 아니므로 넣지 않습니다.
     */
    fun blockedKinds(): List<String> = if (Build.VERSION.SDK_INT < 26) emptyList() else KINDS.filter {
        manager.getNotificationChannel(it)?.importance == NotificationManager.IMPORTANCE_NONE
    }

    fun markAsked() = prefs.edit().putBoolean("asked", true).apply()

    private fun saved() = try {
        prefs.getString(PLAN, null)?.let { JSONObject(it) }
    } catch (_: Exception) {
        null
    }

    private fun items(plan: JSONObject): List<JSONObject> {
        val array = plan.getJSONArray("items")
        return List(array.length()) { array.getJSONObject(it) }
    }

    private fun save(plan: JSONObject, list: List<JSONObject>) {
        plan.put("items", JSONArray(list))
        check(prefs.edit().putString(PLAN, plan.toString()).commit())
    }

    fun replace(args: Map<*, *>): Boolean = try {
        val plan = JSONObject(args)
        val news = plan.getJSONObject(NEWS)
        val previous = saved()
        val known = previous?.optJSONObject(NEWS)?.optInt("known") ?: 0
        news.put("known", maxOf(known, news.getInt("known")))
        for (shown in manager.activeNotifications) {
            if (shown.id == REMINDER_ID || shown.id == REASK_ID) manager.cancel(shown.tag, shown.id)
        }
        if (Build.VERSION.SDK_INT >= 26) {
            val names = plan.getJSONObject("channels")
            for (kind in KINDS) {
                manager.createNotificationChannel(
                    NotificationChannel(kind, names.getString(kind), NotificationManager.IMPORTANCE_DEFAULT)
                )
            }
        }
        restore(previous, plan)
        true
    } catch (_: Exception) {
        false
    }

    fun receive(action: String) {
        val plan = saved() ?: return
        if (action.startsWith(FIRE)) {
            fire(plan, action.removePrefix(FIRE))
        } else {
            restore(plan, plan, late = true, update = action == Intent.ACTION_MY_PACKAGE_REPLACED)
        }
    }

    // [late]: 꺼져 있었거나 시계가 바뀌어 막 지난 예약도 남깁니다(지난 시각의 알람은 바로 울림).
    private fun restore(
        previous: JSONObject?, plan: JSONObject, late: Boolean = false, update: Boolean = false
    ) {
        val clock = NotificationTime(TimeZone.getDefault(), System.currentTimeMillis())
        val news = plan.getJSONObject(NEWS)
        val next = items(plan).filter { item ->
            val kind = item.getString("kind")
            require(kind in KINDS)
            require(item.getString("key").startsWith("$kind-"))
            item.getString("title")
            item.getString("body")
            val at = item.getString("at")
            val allowed = kind != NEWS ||
                (news.getBoolean("enabled") && at.substring(11, 13).toInt() in 10..19)
            allowed && (clock.millis(at) > clock.now || late && clock.stillGood(kind == NEWS, at))
        }.toMutableList()
        require(next.distinctBy { it.getString("key") }.size == next.size)
        val added = if (update && news.getBoolean("enabled")) newRelease(news, clock) else null
        var immediate: JSONObject? = null
        if (added != null) {
            if (clock.millis(added.getString("at")) > clock.now) next.add(added)
            else immediate = added
            news.put("known", added.getString("key").removePrefix("news-").toInt())
        }
        previous?.let { items(it).forEach { item -> cancel(item.getString("key")) } }
        save(plan, next)
        for (item in next) schedule(item, clock)
        immediate?.let { show(it) }
    }

    private fun newRelease(news: JSONObject, clock: NotificationTime): JSONObject? {
        return try {
            val data = context.assets.open("flutter_assets/assets/news/avatar_news.json")
                .bufferedReader().use { it.readText() }
            val releases = JSONObject(data).getJSONArray("releases")
            val byId = List(releases.length()) { releases.getJSONObject(it) }
                .associateBy { it.getInt("id") }
            val id = clock.latestNewId(byId.keys, news.getInt("known")) ?: return null
            val release = byId.getValue(id)
            val lang = news.getString("lang")
            val prefix = news.getString("adPrefix")
            val title = release.getJSONObject("title").getString(lang)
            val body = release.getJSONObject("body").getString(lang)
            require(title.isNotBlank() && body.isNotBlank())
            JSONObject().apply {
                put("key", "news-$id")
                put("kind", NEWS)
                put("at", clock.newsAt(release.getString("opens")))
                put("title", prefix + title)
                put("body", prefix + body + news.getString("offHint"))
            }
        } catch (_: Exception) {
            null
        }
    }

    // 전체 키가 action에 들어가므로 예약끼리는 겹치지 않고, 한 예약의 두 알람은 요청 코드로 나눕니다.
    private fun alarm(key: String, code: Int, flag: Int): PendingIntent? {
        val intent = Intent(context, DiaryNotificationReceiver::class.java).setAction(FIRE + key)
        return PendingIntent.getBroadcast(context, code, intent, PendingIntent.FLAG_IMMUTABLE or flag)
    }

    private fun cancel(key: String) {
        for (code in listOf(IDLE, SOON)) {
            alarm(key, code, PendingIntent.FLAG_NO_CREATE)?.let {
                alarms.cancel(it)
                it.cancel()
            }
        }
    }

    private fun schedule(item: JSONObject, clock: NotificationTime) {
        val at = clock.millis(item.getString("at"))
        val key = item.getString("key")
        fun operation(code: Int) = requireNotNull(alarm(key, code, PendingIntent.FLAG_UPDATE_CURRENT))
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation(IDLE))
        alarms.setWindow(AlarmManager.RTC_WAKEUP, at, SOON_WINDOW, operation(SOON))
    }

    private fun fire(plan: JSONObject, key: String) {
        val list = items(plan).toMutableList()
        val item = list.find { it.getString("key") == key } ?: return
        val clock = NotificationTime(TimeZone.getDefault(), System.currentTimeMillis())
        val at = item.getString("at")
        if (clock.millis(at) > clock.now) {
            schedule(item, clock)
            return
        }
        val news = item.getString("kind") == NEWS
        val good = clock.stillGood(news, at)
        // 절전 모드로 늦어진 소식도 밤에는 보내지 않습니다.
        if (good && news && !clock.daytime) {
            item.put("at", clock.newsAt(at.take(10)))
            save(plan, list)
            schedule(item, clock)
            return
        }
        // 목록에서 빼므로 나중에 온 알람은 위에서 끝납니다. 필요 없어진 알람도 지웁니다.
        list.remove(item)
        save(plan, list)
        cancel(key)
        if (good) show(item)
    }

    @Suppress("MissingPermission")
    private fun show(item: JSONObject) {
        if (visible || status() != "granted") return
        val key = item.getString("key")
        val kind = item.getString("kind")
        val id = when (kind) {
            REMINDER -> REMINDER_ID
            REASK -> REASK_ID
            else -> NEWS_ID
        }
        // 샘플마다 따로 묻는 알림은 나중 것이 앞의 것을 덮지 않게 이름을 붙여 따로 띄웁니다.
        val tag = if (kind == REASK) key else null
        val intent = Intent(context, MainActivity::class.java).setAction(TAP + key)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val tap = PendingIntent.getActivity(context, id, intent, PendingIntent.FLAG_IMMUTABLE)
        val body = item.getString("body")
        val notification = NotificationCompat.Builder(context, kind)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(item.getString("title"))
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(tap)
            .setAutoCancel(true)
            .build()
        manager.notify(tag, id, notification)
    }
}

class DiaryNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val pending = goAsync()
        DiaryNotifications.worker.execute {
            try {
                DiaryNotifications(context.applicationContext).receive(action)
            } catch (_: Exception) {
                // 다음 앱 실행 때 예약을 다시 맞춥니다.
            } finally {
                pending.finish()
            }
        }
    }
}
