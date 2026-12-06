package com.example.netpospricechecker

import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.PersistableBundle

/** Settings delivered by Android Setup Wizard, not by an arbitrary app intent. */
object ProvisioningStore {
    private const val FILE = "networld_provisioning"
    private const val SHOP_URL = "shopUrl"
    private const val SETUP_CODE = "setupCode"
    private const val KIOSK_PASSWORD = "kioskPassword"
    private const val PENDING = "pending"

    private fun prefs(context: Context) = context.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    @Suppress("DEPRECATION")
    fun saveExtras(context: Context, intent: Intent): Boolean {
        val extras = intent.getParcelableExtra<PersistableBundle>(
            DevicePolicyManager.EXTRA_PROVISIONING_ADMIN_EXTRAS_BUNDLE) ?: return false
        val url = extras.getString(SHOP_URL)?.trim() ?: return false
        val code = extras.getString(SETUP_CODE)?.trim() ?: return false
        val kioskPassword = extras.getString(KIOSK_PASSWORD)
        if (!validShopUrl(url) || !code.matches(Regex("[0-9]{6,12}")) ||
            (kioskPassword != null && !KioskCredentials.validPassword(kioskPassword))) return false
        val stored = prefs(context)
        if (stored.getString("configuredUrl", null) == url) return true
        if (kioskPassword != null && !KioskCredentials.hasPassword(context)) {
            KioskCredentials.store(context, kioskPassword)
        }
        return stored.edit().putString(SHOP_URL, url.removeSuffix("/"))
            .putString(SETUP_CODE, code).putBoolean(PENDING, true).commit()
    }

    fun pending(context: Context): Map<String, String>? {
        val stored = prefs(context)
        if (!stored.getBoolean(PENDING, false)) return null
        val url = stored.getString(SHOP_URL, null) ?: return null
        val code = stored.getString(SETUP_CODE, null) ?: return null
        return mapOf(SHOP_URL to url, SETUP_CODE to code)
    }

    fun markConfigured(context: Context, url: String): Boolean {
        val stored = prefs(context)
        if (!stored.getBoolean(PENDING, false) || stored.getString(SHOP_URL, null) != url) return false
        return stored.edit().putString("configuredUrl", url).putBoolean(PENDING, false).commit()
    }

    fun isConfigured(context: Context): Boolean =
        prefs(context).getString("configuredUrl", null) != null

    fun validShopUrl(url: String): Boolean {
        val uri = Uri.parse(url)
        return uri.scheme in listOf("http", "https") && !uri.host.isNullOrBlank() &&
            uri.port in 1..65535 && uri.userInfo == null &&
            (uri.path ?: "") in listOf("", "/") && uri.query == null && uri.fragment == null
    }

    fun markConfiguredFromQr(context: Context, url: String): Boolean {
        if (!validShopUrl(url)) return false
        return prefs(context).edit().putString("configuredUrl", url.removeSuffix("/"))
            .putBoolean(PENDING, false).commit()
    }

}
