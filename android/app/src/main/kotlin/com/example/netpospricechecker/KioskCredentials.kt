package com.example.netpospricechecker

import android.content.Context
import android.util.Base64
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/** Stores only a salted verifier, including when a QR supplies the initial password. */
object KioskCredentials {
    fun validPassword(secret: String): Boolean = secret.length in 8..64

    private fun prefs(context: Context) = context.getSharedPreferences("networld_kiosk", Context.MODE_PRIVATE)

    private fun derive(secret: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(secret.toCharArray(), salt, 210000, 256)
        return try { SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1").generateSecret(spec).encoded }
        finally { spec.clearPassword() }
    }

    fun hasPassword(context: Context): Boolean = prefs(context).contains("hash")

    fun store(context: Context, secret: String) {
        require(validPassword(secret)) { "The admin password must be 8 to 64 characters" }
        val salt = ByteArray(32).also { SecureRandom().nextBytes(it) }
        check(prefs(context).edit()
            .putString("salt", Base64.encodeToString(salt, Base64.NO_WRAP))
            .putString("hash", Base64.encodeToString(derive(secret, salt), Base64.NO_WRAP))
            .commit()) { "Could not save admin password" }
    }

    fun verify(context: Context, secret: String): Boolean {
        val stored = prefs(context)
        val salt = Base64.decode(stored.getString("salt", ""), Base64.NO_WRAP)
        val expected = Base64.decode(stored.getString("hash", ""), Base64.NO_WRAP)
        return MessageDigest.isEqual(expected, derive(secret, salt))
    }
}
