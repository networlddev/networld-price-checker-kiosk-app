package com.example.netpospricechecker

import java.net.URL

object UpdatePolicy {
    const val MAX_APK_BYTES = 268435456L
    fun https(value: String): URL {
        val url = URL(value)
        require(url.protocol == "https" && url.host.isNotBlank() && url.userInfo == null && url.ref == null) {
            "Use a direct HTTPS address without a username, password or fragment"
        }
        return url
    }
    fun sameOrigin(manifest: URL, apk: URL) {
        require(manifest.host.equals(apk.host, true) && manifest.effectivePort() == apk.effectivePort()) {
            "The APK must be hosted on the same HTTPS server as the update file"
        }
    }
    private fun URL.effectivePort() = if (port == -1) defaultPort else port
    fun metadata(size: Long, sha256: String) {
        require(size in 1..MAX_APK_BYTES) { "The APK size must be between 1 byte and 256 MB" }
        require(sha256.matches(Regex("[a-fA-F0-9]{64}"))) { "The update checksum is invalid" }
    }
    fun artifact(packageName: String, expectedPackage: String, version: Long, expectedVersion: Long,
                 installedVersion: Long, signers: Set<String>, installedSigners: Set<String>) {
        require(packageName == expectedPackage) { "This APK belongs to a different app" }
        require(version == expectedVersion && version > installedVersion) { "This APK is not the advertised newer version" }
        require(signers.isNotEmpty() && signers == installedSigners) { "This APK was not signed with the device's existing app signing key" }
    }
}
