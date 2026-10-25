package com.example.netpospricechecker

import android.app.AlertDialog
import android.app.PendingIntent
import android.app.ProgressDialog
import android.app.admin.DevicePolicyManager
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.PackageInstaller
import android.os.Build
import android.os.SystemClock
import android.text.InputType
import android.widget.EditText
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean

@Suppress("DEPRECATION")
class AppUpdater(private val activity: MainActivity) {
    private val prefs get() = activity.getSharedPreferences("networld_updates", 0)
    private var dialog: AlertDialog? = null
    private var cancelled = AtomicBoolean(false)
    @Volatile private var generation = 0
    private val installer get() = activity.packageManager.packageInstaller
    private val manifestAddress get() = prefs.getString("manifestUrl", DEFAULT_MANIFEST)!!

    fun closeUi() {
        generation++
        cancelled.set(true)
        dialog?.dismiss()
        dialog = null
    }
    private fun present(next: AlertDialog, expires: Boolean = true) {
        dialog?.dismiss()
        dialog = next
        next.setCanceledOnTouchOutside(false)
        next.show()
        next.window?.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
        if (expires) next.window?.decorView?.postDelayed({ if (next.isShowing) next.dismiss() }, 60000)
    }
    private fun message(title: String, text: String) {
        present(AlertDialog.Builder(activity).setTitle(title).setMessage(text).setPositiveButton("OK", null).create())
    }
    fun configure() {
        val input = EditText(activity).apply {
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
            setText(manifestAddress)
            setSingleLine()
        }
        val next = AlertDialog.Builder(activity).setTitle("Networld update server")
            .setMessage("Enter the full HTTPS address of latest.json. Devices must trust the server certificate and be able to reach it.")
            .setView(input).setNegativeButton("Cancel", null).setPositiveButton("Save", null).create()
        present(next)
        next.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener {
            try {
                val address = input.text.toString().trim()
                UpdatePolicy.https(address)
                check(prefs.edit().putString("manifestUrl", address).commit())
                next.dismiss()
            } catch (error: Exception) { input.error = error.message }
        }
    }
    private fun packageInfo(path: String? = null): PackageInfo {
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        return if (path == null) activity.packageManager.getPackageInfo(activity.packageName, flags)
        else activity.packageManager.getPackageArchiveInfo(path, flags) ?: error("The downloaded file is not a readable APK")
    }
    private fun version(info: PackageInfo) = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
    private fun digest(bytes: ByteArray) = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it.toInt() and 255) }
    private fun signers(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners else info.signatures
        return signatures?.map { digest(it.toByteArray()) }?.toSet() ?: emptySet()
    }
    private fun connect(url: URL): HttpURLConnection {
        UpdatePolicy.https(url.toString())
        return (url.openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false
            connectTimeout = 15000
            readTimeout = 30000
            useCaches = false
            setRequestProperty("Cache-Control", "no-cache")
        }
    }
    private fun checkCancelled(current: Int) { check(current == generation && !cancelled.get()) { "Update cancelled" } }
    private fun background(task: (Int) -> Unit) {
        cancelled = AtomicBoolean(false)
        val current = ++generation
        val progress = ProgressDialog(activity).apply {
            setTitle("Networld updates")
            setMessage("Checking the update server…")
            setIndeterminate(true)
            setCancelable(false)
            setButton(AlertDialog.BUTTON_NEGATIVE, "Cancel download") { _, _ -> closeUi() }
        }
        present(progress, false)
        Thread {
            try { task(current) }
            catch (error: Exception) {
                activity.runOnUiThread {
                    if (current == generation && !activity.isFinishing && !activity.isDestroyed) {
                        val reason = when (error) {
                            is javax.net.ssl.SSLException -> "The device cannot verify the update server's HTTPS certificate. Ask Networld to check its hostname, certificate chain and the device clock."
                            is java.net.UnknownHostException -> "The update server cannot be found. Check Wi-Fi, DNS and VPN access."
                            is java.net.SocketTimeoutException -> "The update server timed out. Check the connection and try again."
                            else -> error.message ?: "The update could not be completed"
                        }
                        message("Update not installed", reason)
                    }
                }
            }
        }.start()
    }
    private fun ui(current: Int, action: () -> Unit) {
        activity.runOnUiThread {
            if (current == generation && !activity.isFinishing && !activity.isDestroyed && !cancelled.get()) action()
        }
    }
    fun checkUpdates() {
        val policy = activity.getSystemService(android.content.Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        if (!policy.isDeviceOwnerApp(activity.packageName)) {
            message("Enrollment required", "Enroll this device as Device Owner before using managed updates.")
            return
        }
        background { current ->
            val address = UpdatePolicy.https(manifestAddress)
            val connection = connect(address)
            val data = try {
                check(connection.responseCode == 200) { "Update server returned HTTP ${connection.responseCode}. Ask Networld to publish latest.json at the configured address." }
                connection.inputStream.use { input ->
                    val bytes = input.readNBytesCompat(65537)
                    check(bytes.size <= 65536) { "The server update file is too large" }
                    JSONObject(String(bytes, Charsets.UTF_8))
                }
            } finally { connection.disconnect() }
            checkCancelled(current)
            check(data.getInt("schemaVersion") == 1 && data.getString("packageName") == activity.packageName) { "The update server file is not for this app" }
            val installed = version(packageInfo())
            val offered = data.getLong("versionCode")
            if (offered <= installed) {
                ui(current) { message("Up to date", "This device already has the latest available version (build $installed).") }
                return@background
            }
            val apkUrl = UpdatePolicy.https(data.getString("apkUrl"))
            UpdatePolicy.sameOrigin(address, apkUrl)
            val size = data.getLong("sizeBytes")
            val hash = data.getString("sha256").lowercase()
            UpdatePolicy.metadata(size, hash)
            val label = data.optString("versionName", offered.toString()).take(80)
            ui(current) {
                present(AlertDialog.Builder(activity).setTitle("Networld update available")
                    .setMessage("Install version $label (build $offered)?\nDownload: ${size / 1048576} MB.\nYour password, activation and configuration will be kept. Keep the device powered on.")
                    .setNegativeButton("Later", null).setPositiveButton("Download and install") { _, _ ->
                        download(apkUrl, size, hash, offered)
                    }.create())
            }
        }
    }
    private fun download(url: URL, size: Long, expectedHash: String, offered: Long) {
        background { current ->
            val apk = File.createTempFile("networld-update-", ".apk", activity.cacheDir)
            try {
                check(activity.cacheDir.usableSpace > size * 2 + 33554432) { "Not enough free storage for this update" }
                ui(current) { (dialog as? ProgressDialog)?.setMessage("Downloading the verified Networld update…") }
                val connection = connect(url)
                val sha = MessageDigest.getInstance("SHA-256")
                var received = 0L
                val deadline = SystemClock.elapsedRealtime() + 600000
                try {
                    check(connection.responseCode == 200) { "APK download returned HTTP ${connection.responseCode}" }
                    connection.inputStream.use { input ->
                        apk.outputStream().use { output ->
                            val buffer = ByteArray(65536)
                            while (true) {
                                checkCancelled(current)
                                check(SystemClock.elapsedRealtime() < deadline) { "Download exceeded ten minutes; try again on a faster connection" }
                                val count = input.read(buffer)
                                if (count < 0) break
                                received += count
                                check(received <= size) { "The downloaded APK exceeds its advertised size" }
                                output.write(buffer, 0, count)
                                sha.update(buffer, 0, count)
                            }
                        }
                    }
                } finally { connection.disconnect() }
                check(received == size) { "The APK download is incomplete" }
                val actualHash = sha.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
                check(actualHash == expectedHash) { "The APK checksum does not match; nothing was installed" }
                val installed = packageInfo()
                val candidate = packageInfo(apk.absolutePath)
                UpdatePolicy.artifact(candidate.packageName, activity.packageName, version(candidate), offered,
                    version(installed), signers(candidate), signers(installed))
                check((candidate.applicationInfo?.minSdkVersion ?: Int.MAX_VALUE) <= Build.VERSION.SDK_INT) { "The update requires a newer Android version" }
                checkCancelled(current)
                ui(current) { (dialog as? ProgressDialog)?.apply { setMessage("Installing update. Keep the device powered on…"); getButton(AlertDialog.BUTTON_NEGATIVE)?.isEnabled = false } }
                install(apk, offered, current)
            } finally { apk.delete() }
        }
    }
    private fun install(apk: File, offered: Long, current: Int) {
        checkCancelled(current)
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(activity.packageName)
            setSize(apk.length())
            if (Build.VERSION.SDK_INT >= 31) setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                session.openWrite("base.apk", 0, apk.length()).use { output ->
                    apk.inputStream().use { it.copyTo(output) }
                    session.fsync(output)
                }
                checkCancelled(current)
                check(prefs.edit().putInt("sessionId", id).putLong("expectedVersion", offered)
                    .remove("result").commit())
                val intent = Intent(activity, UpdateInstallReceiver::class.java).setAction("com.example.netpospricechecker.UPDATE_RESULT")
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                val callback = PendingIntent.getBroadcast(activity, id, intent, flags)
                session.commit(callback.intentSender)
            }
        } catch (error: Exception) {
            try { installer.abandonSession(id) } catch (_: Exception) { }
            prefs.edit().putInt("sessionId", -1).commit()
            throw error
        }
    }
    companion object {
        const val DEFAULT_MANIFEST = "https://192.168.3.246:8445/latest.json"
    }
}

private fun java.io.InputStream.readNBytesCompat(limit: Int): ByteArray {
    val output = java.io.ByteArrayOutputStream()
    val buffer = ByteArray(4096)
    while (output.size() < limit) {
        val count = read(buffer, 0, minOf(buffer.size, limit - output.size()))
        if (count < 0) break
        output.write(buffer, 0, count)
    }
    return output.toByteArray()
}
