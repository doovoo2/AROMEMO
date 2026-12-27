package com.aromemo.app

import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.GregorianCalendar
import java.util.Locale
import java.util.TimeZone

/** API 24에서도 현지 날짜와 시각을 그대로 다시 계산합니다. */
internal class NotificationTime(private val zone: TimeZone, val now: Long) {
    private val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.ROOT).apply {
        timeZone = zone
    }
    private val strict = SimpleDateFormat(format.toPattern(), Locale.ROOT).apply {
        timeZone = TimeZone.getTimeZone("UTC")
        isLenient = false
    }
    private val local = format.format(Date(now))
    private val today = local.take(10)
    val daytime = local.substring(11, 13).toInt() in 10..19

    fun millis(at: String): Long {
        require(at.matches(Regex("""[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}""")))
        // 잘못된 날짜는 거르고, 서머타임으로 사라진 시각만 전환 폭만큼 뒤로 보냅니다.
        requireNotNull(strict.parse(at))
        return requireNotNull(format.parse(at)).time
    }

    private fun isToday(at: String) = at.take(10) == today

    // 늦게 깨어난 예약도 일기 알림은 2시간, 소식은 그날까지 보냅니다.
    fun stillGood(news: Boolean, at: String) =
        if (news) isToday(at) else now - millis(at) <= 2 * 60 * 60 * 1000L

    // 이미 공개했고 낮이면 즉시, 그 밖에는 다음 낮 11시입니다.
    fun newsAt(opens: String): String {
        val release = opens + "T11:00"
        millis(release)
        if (opens > today) return release
        if (daytime) return local
        val next = GregorianCalendar(zone, Locale.ROOT).apply {
            timeInMillis = now
            if (get(Calendar.HOUR_OF_DAY) >= 20) add(Calendar.DAY_OF_MONTH, 1)
        }
        return format.format(next.time).take(10) + "T11:00"
    }

    fun latestNewId(ids: Collection<Int>, known: Int): Int? = ids.maxOrNull()?.takeIf { it > known }
}
