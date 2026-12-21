package com.salman.muktopath

import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muktopath/native")
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences("muktopath", Context.MODE_PRIVATE)
                when (call.method) {
                    "prefsAll" -> {
                        val out = HashMap<String, Any?>()
                        for ((k, v) in prefs.all) {
                            out[k] = when {
                                v is String && v.startsWith("\u0000L\u0000") ->
                                    if (v.length == 3) emptyList<String>()
                                    else v.substring(3).split("\u0001")
                                v is String && v.startsWith("\u0000D\u0000") ->
                                    v.substring(3).toDoubleOrNull()
                                v is Float -> v.toDouble()
                                v is Set<*> -> v.map { it.toString() }
                                else -> v
                            }
                        }
                        result.success(out)
                    }
                    "prefsSet" -> {
                        val key = call.argument<String>("key")!!
                        val value = call.argument<Any>("value")
                        val e = prefs.edit()
                        when (value) {
                            is String -> e.putString(key, value)
                            is Boolean -> e.putBoolean(key, value)
                            is Int -> e.putInt(key, value)
                            is Long -> e.putLong(key, value)
                            is Double -> e.putString(key, "\u0000D\u0000$value")
                            is List<*> -> e.putString(
                                key,
                                "\u0000L\u0000" + value.joinToString("\u0001") { it.toString() }
                            )
                            null -> e.remove(key)
                            else -> e.putString(key, value.toString())
                        }
                        e.apply()
                        result.success(null)
                    }
                    "cacheDir" -> result.success(cacheDir.absolutePath)
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val i = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(i, null))
                        result.success(null)
                    }
                    "shareFile" -> {
                        val path = call.argument<String>("path")!!
                        val text = call.argument<String>("text") ?: ""
                        val uri = Uri.parse(
                            "content://com.salman.muktopath.provider/" + File(path).name
                        )
                        val i = Intent(Intent.ACTION_SEND).apply {
                            type = "application/pdf"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            putExtra(Intent.EXTRA_SUBJECT, text)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(i, null))
                        result.success(null)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        } catch (_: Exception) {
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
