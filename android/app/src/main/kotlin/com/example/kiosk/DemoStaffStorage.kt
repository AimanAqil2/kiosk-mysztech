package com.example.kiosk

import android.content.Context
import android.content.pm.ApplicationInfo
import android.system.Os
import android.util.AtomicFile
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import org.json.JSONObject
import java.io.File

// Offline design-demo compatibility only. Never stores a raw PIN or app/API
// credentials. No exported Android component, external path, or delete/reset API.
internal object DemoStaffStorage {
    fun register(context: Context, messenger: BinaryMessenger) {
        val channel = MethodChannel(
            messenger, "mysztech/demo_staff_storage", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        )
        channel.setMethodCallHandler({ call, result ->
            if (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) {
                result.error("demo_disabled", "Demo storage is disabled in this build.", null)
                return@setMethodCallHandler
            }
            try {
                // A pre-existing protected PIN must never be treated as absent
                // merely because this device cannot open its keystore.
                // Check file presence rather than SharedPreferences.all: Android
                // may return an empty map for corrupt XML, which is not proof
                // that a previously protected PIN never existed.
                val protectedFile = File(context.applicationInfo.dataDir, "shared_prefs/FlutterSecureStorage.xml")
                check(!protectedFile.exists() && !File(protectedFile.path + ".bak").exists())

                val directory = File(context.noBackupFilesDir, "mysztech-demo-staff")
                check(directory.isDirectory || directory.mkdirs())
                Os.chmod(directory.path, 448) // 0700: app owner only.
                val base = File(directory, "verifier-v1.json")
                val file = AtomicFile(base)
                when (call.method) {
                    "readVerifier" -> {
                        if (!base.exists() && !File(base.path + ".bak").exists()) {
                            result.success(null)
                        } else {
                            val value = file.openRead().bufferedReader(Charsets.UTF_8).use { it.readText() }
                            Os.chmod(base.path, 384) // 0600: app owner only.
                            result.success(value)
                        }
                    }
                    "writeVerifier" -> {
                        val value = requireNotNull(call.argument<String>("verifier"))
                        val data = JSONObject(value)
                        val fields = setOf("version", "salt", "hash", "iterations", "failures", "blockedUntil")
                        require(data.keys().asSequence().toSet() == fields)
                        require(data.getInt("version") == 1)
                        require(Base64.decode(data.getString("salt"), Base64.DEFAULT).size == 32)
                        require(Base64.decode(data.getString("hash"), Base64.DEFAULT).size == 32)
                        require(data.getInt("iterations") in 1000..1000000)
                        require(data.getInt("failures") in 0..5)
                        val stream = file.startWrite()
                        try {
                            Os.fchmod(stream.fd, 384)
                            stream.write(value.toByteArray(Charsets.UTF_8))
                            file.finishWrite(stream)
                        } catch (failure: Exception) {
                            file.failWrite(stream)
                            throw failure
                        }
                        check(file.openRead().bufferedReader(Charsets.UTF_8).use { it.readText() } == value)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (failure: Exception) {
                // Deliberately omit file contents, verifier and native exception
                // details from messages/logs. Failed reads do not create a PIN.
                result.error("demo_storage_unavailable", "Demo staff storage is unavailable.", null)
            }
        })
    }
}
