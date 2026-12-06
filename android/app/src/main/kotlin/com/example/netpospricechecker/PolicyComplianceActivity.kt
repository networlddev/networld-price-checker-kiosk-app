package com.example.netpospricechecker

import android.app.Activity
import android.os.Bundle
import android.util.Log

/** Save QR extras for Flutter to verify after Setup Wizard completes. */
class PolicyComplianceActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            if (!ProvisioningStore.saveExtras(this, intent)) {
                Log.e("NetworldProvisioning", "QR is missing valid shop settings")
            }
        } catch (error: Exception) {
            Log.e("NetworldProvisioning", "Could not save QR settings during enrollment", error)
        }
        // Setup Wizard must receive this result before Home or kiosk policies are applied.
        // MainActivity applies those policies after the shop URL has passed validation.
        setResult(RESULT_OK)
        finish()
    }
}
