package com.example.netpospricechecker

import org.junit.Assert.*
import org.junit.Test

class UpdatePolicyTest {
    private fun rejected(action: () -> Unit) {
        try { action(); fail("Expected rejected update") } catch (_: IllegalArgumentException) { }
    }
    @Test fun rejectsHttpCredentialsAndCrossOriginDownloads() {
        rejected { UpdatePolicy.https("http://NETWORLD-TECH/latest.json") }
        rejected { UpdatePolicy.https("https://user:pass@NETWORLD-TECH/latest.json") }
        val origin = UpdatePolicy.https("https://NETWORLD-TECH/latest.json")
        rejected { UpdatePolicy.sameOrigin(origin, UpdatePolicy.https("https://another-host/app.apk")) }
        rejected { UpdatePolicy.sameOrigin(origin, UpdatePolicy.https("https://NETWORLD-TECH:8443/app.apk")) }
        UpdatePolicy.sameOrigin(origin, UpdatePolicy.https("https://networld-tech:443/app.apk"))
    }
    @Test fun rejectsMalformedChecksumAndOversizedDownload() {
        rejected { UpdatePolicy.metadata(1, "bad") }
        rejected { UpdatePolicy.metadata(0, "a".repeat(64)) }
        rejected { UpdatePolicy.metadata(UpdatePolicy.MAX_APK_BYTES + 1, "a".repeat(64)) }
        UpdatePolicy.metadata(161950261, "a".repeat(64))
    }
    @Test fun rejectsOtherAppsSigningKeysAndDowngrades() {
        rejected { UpdatePolicy.artifact("other", "ours", 6, 6, 5, setOf("key"), setOf("key")) }
        rejected { UpdatePolicy.artifact("ours", "ours", 6, 6, 5, setOf("wrong"), setOf("key")) }
        rejected { UpdatePolicy.artifact("ours", "ours", 5, 5, 5, setOf("key"), setOf("key")) }
        rejected { UpdatePolicy.artifact("ours", "ours", 7, 6, 5, setOf("key"), setOf("key")) }
        rejected { UpdatePolicy.artifact("ours", "ours", 6, 6, 5, emptySet(), emptySet()) }
        UpdatePolicy.artifact("ours", "ours", 6, 6, 5, setOf("key"), setOf("key"))
    }
}
