package com.example.netpospricechecker

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class KioskAdminReceiver : DeviceAdminReceiver() {
    override fun onProfileProvisioningComplete(context: Context, intent: Intent) {
        try {
            if (!ProvisioningStore.saveExtras(context, intent)) {
                Log.e("NetworldProvisioning", "Provisioning finished without valid shop settings")
            }
        } catch (error: Exception) {
            Log.e("NetworldProvisioning", "Could not save QR settings after enrollment", error)
        }
    }
}
