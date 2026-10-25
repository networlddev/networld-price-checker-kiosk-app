package com.example.netpospricechecker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller

class UpdateInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences("networld_updates", Context.MODE_PRIVATE)
        val expected = prefs.getInt("sessionId", -1)
        if (expected < 0) return
        if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            val info = context.packageManager.getPackageInfo(context.packageName, 0)
            val installed = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
            val message = if (installed >= prefs.getLong("expectedVersion", Long.MAX_VALUE))
                "Update installed successfully (build $installed). Kiosk mode is being restored."
                else "The app restarted before the requested update was confirmed. Check for updates again."
            finish(context, message)
            return
        }
        if (intent.action != "com.example.netpospricechecker.UPDATE_RESULT" ||
            intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -2) != expected) return
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val message = when (status) {
            PackageInstaller.STATUS_SUCCESS -> "Update installed successfully. Kiosk mode is being restored."
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                try { context.packageManager.packageInstaller.abandonSession(expected) } catch (_: Exception) { }
                "This device requires Android installation confirmation. The managed update was stopped; kiosk protection remains active. Contact Networld for this model's update setup."
            }
            PackageInstaller.STATUS_FAILURE_STORAGE -> "Update not installed: not enough free storage."
            PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> "Update not installed: this APK is incompatible with the device."
            PackageInstaller.STATUS_FAILURE_CONFLICT -> "Update not installed: Android rejected the package or signing identity."
            else -> "Update not installed (Android status $status). The existing app and kiosk configuration are retained."
        }
        finish(context, message)
    }
    private fun finish(context: Context, message: String) {
        context.getSharedPreferences("networld_updates", Context.MODE_PRIVATE).edit()
            .putString("result", message).putInt("sessionId", -1).commit()
        try {
            context.startActivity(Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP))
        } catch (error: Exception) { android.util.Log.e("NetworldUpdates", "Open the price checker to restore kiosk", error) }
    }
}
