package com.aromemo.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** 시스템 파일 선택기를 통해 암호화된 임시 파일 하나만 옮깁니다. */
class BackupDocuments(private val activity: Activity) {
    private val requestCode = 4103
    private val maxBytes = 64L * 1024 * 1024
    private data class Job(val file: File, val save: Boolean, val reply: MethodChannel.Result)
    private var pending: Job? = null

    fun pick(name: String?, save: Boolean, reply: MethodChannel.Result) {
        if (name == null || !Regex("aromemo-[0-9a-f]{32}[.]tmp").matches(name) || pending != null) {
            reply.error("invalid", null, null)
            return
        }
        val file = File(activity.cacheDir, name)
        if (file.canonicalFile.parentFile != activity.cacheDir.canonicalFile ||
            (if (save) !file.isFile || file.length() !in 1..maxBytes else file.exists())) {
            reply.error("invalid", null, null)
            return
        }
        pending = Job(file, save, reply)
        val intent = Intent(if (save) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        intent.type = if (save) "application/octet-stream" else "*/*"
        if (save) {
            val date = SimpleDateFormat("yyyyMMdd-HHmmss", Locale.ROOT).format(Date())
            intent.putExtra(Intent.EXTRA_TITLE, "Aromemo-$date.aromemo")
        }
        try {
            activity.startActivityForResult(intent, requestCode)
        } catch (_: Exception) {
            pending = null
            reply.error("picker", null, null)
        }
    }

    fun finish(code: Int, result: Int, data: Intent?): Boolean {
        if (code != requestCode) return false
        val job = pending ?: return true
        val uri = data?.data
        if (result != Activity.RESULT_OK || uri == null || uri.scheme != "content") {
            pending = null
            if (result == Activity.RESULT_CANCELED) job.reply.success(false)
            else job.reply.error("picker", null, null)
            return true
        }
        Thread {
            val failure = try {
                transfer(job, uri)
                null
            } catch (_: TooLarge) {
                "size"
            } catch (_: Exception) {
                "io"
            }
            activity.runOnUiThread {
                pending = null
                if (failure == null) job.reply.success(true)
                else job.reply.error(failure, null, null)
            }
        }.start()
        return true
    }

    private class TooLarge : Exception()

    private fun copy(input: InputStream, output: OutputStream?): ByteArray {
        val hash = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(64 * 1024)
        var size = 0L
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            if (n == 0) throw java.io.IOException()
            size += n
            if (size > maxBytes) throw TooLarge()
            hash.update(buffer, 0, n)
            output?.write(buffer, 0, n)
        }
        check(size > 0)
        return hash.digest()
    }

    private fun transfer(job: Job, uri: Uri) {
        val resolver = activity.contentResolver
        if (job.save) {
            val expected = job.file.inputStream().use { input ->
                requireNotNull(resolver.openOutputStream(uri, "wt")).use { copy(input, it) }
            }
            // 저장소가 쓰기 완료를 알린 뒤 실제 파일을 다시 읽어 확인합니다.
            val saved = requireNotNull(resolver.openInputStream(uri)).use { copy(it, null) }
            check(expected.contentEquals(saved))
        } else {
            check(job.file.createNewFile())
            requireNotNull(resolver.openInputStream(uri)).use { input ->
                job.file.outputStream().use { copy(input, it) }
            }
        }
    }
}
