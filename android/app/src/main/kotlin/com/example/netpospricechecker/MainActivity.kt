package com.example.netpospricechecker

import android.app.AlertDialog
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Intent
import android.content.IntentFilter
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.os.Build
import android.os.SystemClock
import android.os.UserManager
import android.provider.Settings
import android.text.InputType
import android.text.Editable
import android.text.TextWatcher
import android.view.WindowManager
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Toast
import android.widget.TextView
import android.widget.ScrollView
import android.widget.Spinner
import android.widget.ArrayAdapter
import android.widget.AdapterView
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val policy get() = getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager
    private val admin get() = ComponentName(this, KioskAdminReceiver::class.java)
    private val prefs get() = getSharedPreferences("networld_kiosk", MODE_PRIVATE)
    private val owner get() = policy.isDeviceOwnerApp(packageName)
    private val enabled get() = prefs.getBoolean("enabled", false)
    private lateinit var shopConnectionChannel: MethodChannel
    private var shopConnection = emptyMap<String, String>()
    private var adminOpen = false
    private var adminDialog: AlertDialog? = null
    private var maintenance = false
    private var activityResumed = false
    private var flutterFrameDisplayed = false
    private var restorePosted = false
    private var restoredThisResume = false
    // Surface mode holds the first Android draw until Dart paints. A Home app
    // must establish a focusable window promptly, even during a slow cold boot.
    override fun getRenderMode(): RenderMode = RenderMode.texture

    private val restoreKiosk = Runnable {
        restorePosted = false
        if (!canRestoreKiosk() || restoredThisResume || activationInProgress) return@Runnable
        if (owner && enabled) {
            restoredThisResume = true
            guarded { lockKiosk() }
        }
    }

    private fun canRestoreKiosk() = activityResumed && flutterFrameDisplayed &&
        window.decorView.hasWindowFocus() && !maintenance && !isFinishing && !isDestroyed

    private fun scheduleKioskRestore() {
        if (!canRestoreKiosk() || restorePosted || restoredThisResume) return
        restorePosted = true
        window.decorView.post(restoreKiosk)
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        flutterFrameDisplayed = true
        android.util.Log.i("NetworldStartup", "Flutter first frame displayed")
        scheduleKioskRestore()
    }

    override fun onFlutterUiNoLongerDisplayed() {
        flutterFrameDisplayed = false
        super.onFlutterUiNoLongerDisplayed()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) scheduleKioskRestore()
    }

    private var activationInProgress = false
    private var updater: AppUpdater? = null
    private fun updates(): AppUpdater = updater ?: AppUpdater(this).also { updater = it }

    private fun showUpdateResult() {
        val state = getSharedPreferences("networld_updates", MODE_PRIVATE)
        val result = state.getString("result", null) ?: return
        state.edit().remove("result").apply()
        val notice = AlertDialog.Builder(this).setTitle("Networld updates")
            .setMessage(result).setPositiveButton("OK", null).create()
        notice.setCanceledOnTouchOutside(false)
        adminDialog = notice
        notice.show()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        updater?.closeUi()
        showUpdateResult()
    }
    private val restrictions = arrayOf(UserManager.DISALLOW_SAFE_BOOT,
        UserManager.DISALLOW_FACTORY_RESET, UserManager.DISALLOW_ADD_USER,
        UserManager.DISALLOW_DEBUGGING_FEATURES, UserManager.DISALLOW_CREATE_WINDOWS)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shopConnectionChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "networld/shop_connection")
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "networld/kiosk")
            .setMethodCallHandler { call, result ->
                if (call.method == "showAdmin") {
                    shopConnection = listOf("host", "port", "protocol", "lastScanBarcode", "lastScanLength", "lastScanUrl", "lastScanStatus", "lastScanResponse").mapNotNull { key ->
                        call.argument<String>(key)?.let { key to it }
                    }.toMap()
                    showAdmin()
                    result.success(null)
                } else if (call.method == "preferredCameraFacing") {
                    try {
                        val cameras = getSystemService(CAMERA_SERVICE) as CameraManager
                        val facings = cameras.cameraIdList.mapNotNull { id ->
                            cameras.getCameraCharacteristics(id).get(CameraCharacteristics.LENS_FACING)
                        }
                        result.success(when {
                            facings.contains(CameraCharacteristics.LENS_FACING_BACK) -> "back"
                            facings.contains(CameraCharacteristics.LENS_FACING_FRONT) -> "front"
                            else -> "none"
                        })
                    } catch (error: Exception) {
                        result.error("CAMERA_CHECK_FAILED", error.message, null)
                    }
                } else if (call.method == "canEnableFromQr") {
                    val secret = call.argument<String>("kioskPassword")
                    result.success(owner && secret != null && KioskCredentials.validPassword(secret) &&
                        (!KioskCredentials.hasPassword(this) || KioskCredentials.verify(this, secret)))
                } else if (call.method == "isDeviceOwner") {
                    result.success(owner)
                } else if (call.method == "enableFromQr") {
                    val secret = call.argument<String>("kioskPassword")
                    val url = call.argument<String>("shopUrl")
                    if (!owner) {
                        result.error("NOT_DEVICE_OWNER", "This app has not been enrolled as Device Owner.", null)
                    } else if (secret == null || !KioskCredentials.validPassword(secret) || url == null ||
                        !ProvisioningStore.validShopUrl(url)) {
                        result.error("INVALID_QR", "The kiosk QR has invalid setup details.", null)
                    } else if (KioskCredentials.hasPassword(this) &&
                        !KioskCredentials.verify(this, secret)) {
                        result.error("PASSWORD_MISMATCH", "This device already has a different maintenance password.", null)
                    } else if (activationInProgress) {
                        result.error("KIOSK_BUSY", "Kiosk setup is already in progress.", null)
                    } else {
                        try {
                            if (!KioskCredentials.hasPassword(this)) KioskCredentials.store(this, secret)
                            check(ProvisioningStore.markConfiguredFromQr(this, url)) { "Could not save kiosk setup" }
                            lockKiosk(
                                onLocked = { result.success(true) },
                                onError = { error -> result.error("KIOSK_FAILED", error.message, null) }
                            )
                        } catch (error: Exception) {
                            result.error("KIOSK_FAILED", error.message, null)
                        }
                    }
                } else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "networld/provisioning")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPending" -> result.success(ProvisioningStore.pending(this))
                    "markConfigured" -> {
                        val url = call.argument<String>("shopUrl")
                        val saved = owner && url != null && ProvisioningStore.markConfigured(this, url)
                        result.success(saved)
                        if (saved) window.decorView.postDelayed({ showProvisioningKioskSetup() }, 500)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        // Maintenance authority is never persisted; returning or restarting locks again.
        maintenance = false
        activityResumed = true
        restoredThisResume = false
        showUpdateResult()
        scheduleKioskRestore()
        window.decorView.postDelayed({ showProvisioningKioskSetup() }, 500)
    }

    override fun onPause() {
        activityResumed = false
        window.decorView.removeCallbacks(restoreKiosk)
        restorePosted = false
        updater?.closeUi()
        // Never retain an authenticated menu when the app leaves the foreground.
        adminDialog?.dismiss()
        adminDialog = null
        adminOpen = false
        super.onPause()
    }

    @Deprecated("Legacy Android back handling")
    override fun onBackPressed() {
        if (owner && enabled && !maintenance) return
        super.onBackPressed()
    }

    private fun guarded(action: () -> Unit) {
        try { action() } catch (e: Exception) {
            AlertDialog.Builder(this).setTitle("Kiosk setup failed")
                .setMessage("Kiosk could not be enabled. ${e.message ?: e.javaClass.simpleName}. Use the password menu to open maintenance settings and contact Networld.")
                .setPositiveButton("OK", null).show()
        }
    }

    private fun lockKiosk(onLocked: () -> Unit = {}, onError: ((Exception) -> Unit)? = null) {
        if (activationInProgress) return
        activationInProgress = true
        val wasEnabled = enabled
        var stage = "checking device enrollment"
        var startedHere = false
        val manager = getSystemService(ACTIVITY_SERVICE) as android.app.ActivityManager

        fun fail(error: Exception) {
            activationInProgress = false
            android.util.Log.e("NetworldKiosk", "Activation failed while $stage", error)
            onError?.invoke(error)
            if (!wasEnabled) {
                prefs.edit().putBoolean("enabled", false).commit()
                restrictions.forEach {
                    try { policy.clearUserRestriction(admin, it) }
                    catch (cleanup: Exception) { android.util.Log.e("NetworldKiosk", "Restriction recovery failed", cleanup) }
                }
                try { policy.setStatusBarDisabled(admin, false) }
                catch (cleanup: Exception) { android.util.Log.e("NetworldKiosk", "Status bar recovery failed", cleanup) }
                try { if (startedHere) stopLockTask() }
                catch (cleanup: Exception) { android.util.Log.e("NetworldKiosk", "Lock task recovery failed", cleanup) }
                try { policy.clearPackagePersistentPreferredActivities(admin, packageName) }
                catch (cleanup: Exception) { android.util.Log.e("NetworldKiosk", "Home recovery failed", cleanup) }
            }
            if (!isFinishing && !isDestroyed) guarded {
                throw IllegalStateException("Failed while $stage: ${error.message ?: error.javaClass.simpleName}", error)
            }
        }

        fun finishActivation() {
            try {
                stage = "setting the price checker as Home"
                val filter = IntentFilter(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_HOME)
                    addCategory(Intent.CATEGORY_DEFAULT)
                }
                policy.addPersistentPreferredActivity(admin, filter, ComponentName(this, MainActivity::class.java))
                stage = "restricting system settings"
                restrictions.filter { it != UserManager.DISALLOW_DEBUGGING_FEATURES }
                    .forEach { policy.addUserRestriction(admin, it) }
                stage = "restricting the notification panel"
                check(policy.setStatusBarDisabled(admin, true)) { "Android refused the status bar policy" }
                // A retained screen PIN is compatible with managed Lock Task Mode.
                if (!policy.setKeyguardDisabled(admin, true)) {
                    android.util.Log.w("NetworldKiosk", "Keyguard retained; screen PIN or vendor policy is active")
                }
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                stage = "saving kiosk activation"
                if (!wasEnabled) {
                    check(prefs.edit().putBoolean("enabled", true).commit()) { "Could not save kiosk state" }
                }
                stage = "restricting USB debugging"
                policy.addUserRestriction(admin, UserManager.DISALLOW_DEBUGGING_FEATURES)
                activationInProgress = false
                onLocked()
            } catch (error: Exception) { fail(error) }
        }

        try {
            check(owner && prefs.contains("hash")) { "Device Owner and an admin password are required" }
            stage = "allowlisting the price checker"
            policy.setLockTaskPackages(admin, arrayOf(packageName))
            if (Build.VERSION.SDK_INT >= 28) {
                policy.setLockTaskFeatures(admin, DevicePolicyManager.LOCK_TASK_FEATURE_NONE)
            }
            check(policy.isLockTaskPermitted(packageName)) { "Android did not allowlist this app" }
            stage = "starting Android Lock Task Mode"
            check(manager.lockTaskModeState != android.app.ActivityManager.LOCK_TASK_MODE_PINNED) {
                "Exit ordinary screen pinning first"
            }
            if (manager.lockTaskModeState == android.app.ActivityManager.LOCK_TASK_MODE_NONE) {
                startedHere = true
                startLockTask()
            }
            val deadline = SystemClock.elapsedRealtime() + 5000
            // Android may complete the transition after startLockTask returns.
            fun confirmLock() {
                if (isFinishing || isDestroyed || maintenance) {
                    fail(IllegalStateException("Activation interrupted; reopen the app and retry"))
                    return
                }
                if (manager.lockTaskModeState == android.app.ActivityManager.LOCK_TASK_MODE_LOCKED) {
                    finishActivation()
                } else if (SystemClock.elapsedRealtime() < deadline) {
                    window.decorView.postDelayed({ confirmLock() }, 100)
                } else {
                    fail(IllegalStateException("Android did not enter managed Lock Task Mode within five seconds"))
                }
            }
            window.decorView.post { confirmLock() }
        } catch (error: Exception) { fail(error) }
    }

    private fun showAdmin() {
        if (adminOpen) return
        if (Build.VERSION.SDK_INT < 24) {
            Toast.makeText(this, "Networld kiosk requires Android 7 or later", Toast.LENGTH_LONG).show()
            return
        }
        passwordDialog(!prefs.contains("hash"))
    }

    private fun showProvisioningKioskSetup() {
        if (!owner || !ProvisioningStore.isConfigured(this) || enabled ||
            !activityResumed || !flutterFrameDisplayed || adminOpen || maintenance ||
            isFinishing || isDestroyed || activationInProgress) return
        if (prefs.contains("hash")) guarded { lockKiosk() }
        else passwordDialog(true)
    }

    private fun passwordField(hint: String) = EditText(this).apply {
        this.hint = hint
        inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        isSingleLine = true
        if (Build.VERSION.SDK_INT >= 26) {
            importantForAutofill = android.view.View.IMPORTANT_FOR_AUTOFILL_NO
        }
    }

    private fun passwordDialog(setup: Boolean) {
        adminOpen = true
        val password = passwordField(if (setup) "New password (8 to 64 characters)" else "Networld password")
        val confirmation = passwordField("Confirm password")
        val fields = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 8, 32, 8)
            addView(password)
            if (setup) addView(confirmation)
        }
        val dialog = AlertDialog.Builder(this)
            .setTitle(if (setup) "Set Networld admin password" else "Networld administrator")
            .setMessage(if (setup) "Set a unique password before enabling kiosk mode. Store it in Networld's password vault." else "Enter the device password to manage kiosk mode.")
            .setView(fields).setNegativeButton("Cancel", null)
            .setPositiveButton(if (setup) "Save" else "Unlock", null).create()
        adminDialog = dialog
        dialog.setCanceledOnTouchOutside(false)
        dialog.setOnDismissListener { adminOpen = false }
        dialog.setOnShowListener {
            dialog.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener {
                val secret = password.text.toString()
                if (setup && (!KioskCredentials.validPassword(secret) || secret != confirmation.text.toString())) {
                    password.error = "Use 8 to 64 characters and matching confirmation"
                    return@setOnClickListener
                }
                val now = SystemClock.elapsedRealtime()
                // Persist the penalty across process restarts; elapsed time resets after reboot.
                val last = prefs.getLong("attemptTime", 0)
                val blocked = prefs.getBoolean("blocked", false)
                if (!setup && blocked && (now < last || now - last < 60000)) {
                    password.error = "Too many attempts. Wait 60 seconds."
                    if (now < last) prefs.edit().putLong("attemptTime", now).commit()
                    return@setOnClickListener
                }
                val button = dialog.getButton(AlertDialog.BUTTON_POSITIVE)
                button.isEnabled = false
                Thread {
                    try {
                        val accepted = if (setup) { KioskCredentials.store(this, secret); true }
                            else KioskCredentials.verify(this, secret)
                        if (!setup) {
                            val failures = if (accepted) 0 else prefs.getInt("failures", 0) + 1
                            prefs.edit().putInt("failures", failures)
                                .putBoolean("blocked", failures >= 5)
                                .putLong("attemptTime", SystemClock.elapsedRealtime()).commit()
                        }
                        runOnUiThread {
                            if (isFinishing || isDestroyed || !dialog.isShowing) return@runOnUiThread
                            button.isEnabled = true
                            password.text.clear()
                            confirmation.text.clear()
                            if (accepted) {
                                dialog.dismiss()
                                if (setup && owner && ProvisioningStore.isConfigured(this@MainActivity)) {
                                    window.decorView.post { showProvisioningKioskSetup() }
                                } else showActions()
                            }
                            else password.error = "Incorrect password"
                        }
                    } catch (e: Exception) {
                        runOnUiThread { button.isEnabled = true; password.error = "Password storage unavailable" }
                    }
                }.start()
            }
        }
        dialog.show()
    }

    private fun showShopConnection() {
        adminOpen = true
        val host = shopConnection["host"]
        var message = if (host.isNullOrBlank()) {
            "No saved shop connection is available yet. Finish the app's shop-server setup first."
        } else {
            "Host / IP: $host\nPort: "+shopConnection["port"]+
                "\nProtocol: "+shopConnection["protocol"]+
                "\n\nSaved server used for prices, stock, logo and adverts."
        }
        shopConnection["lastScanBarcode"]?.let { code ->
            message += "\n\nLast received barcode: $code ("+shopConnection["lastScanLength"]+" characters)"+
                "\nRequest: "+shopConnection["lastScanUrl"]+
                "\nResult: "+shopConnection["lastScanStatus"]+
                "\nResponse: "+(shopConnection["lastScanResponse"] ?: "No response received")
        }
        val dialog = AlertDialog.Builder(this).setTitle("Saved shop connection")
            .setMessage(message).setPositiveButton("Close", null)
            .setNeutralButton("Edit IP / port") { _, _ ->
                window.decorView.post {
                    if (activityResumed && !maintenance && !isFinishing && !isDestroyed) editShopConnection()
                }
            }.create()
        adminDialog = dialog
        dialog.setCanceledOnTouchOutside(false)
        dialog.setOnDismissListener { adminOpen = false }
        dialog.show()
        dialog.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        dialog.window?.decorView?.postDelayed({ if (dialog.isShowing) dialog.dismiss() }, 60000)
    }

    private fun editShopConnection() {
        adminOpen = true
        val host = EditText(this).apply {
            hint = "Server IP or hostname"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
            isSingleLine = true
            setText(shopConnection["host"] ?: "")
        }
        val port = EditText(this).apply {
            hint = "Port"
            inputType = InputType.TYPE_CLASS_NUMBER
            isSingleLine = true
            setText(shopConnection["port"] ?: "80")
        }
        val protocol = Spinner(this).apply {
            adapter = ArrayAdapter(this@MainActivity, android.R.layout.simple_spinner_dropdown_item,
                arrayOf("HTTP", "HTTPS"))
            setSelection(if (shopConnection["protocol"] == "HTTPS") 1 else 0)
        }
        val barcode = EditText(this).apply {
            hint = "Test barcode (default 1111111)"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
            isSingleLine = true
            setText(shopConnection["lastScanBarcode"] ?: "1111111")
        }
        val response = TextView(this).apply {
            textSize = 14f
            text = "Test the entered barcode before saving. The current connection stays unchanged until Save."
            setTextIsSelectable(true)
            setPadding(0, 20, 0, 8)
        }
        val fields = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(28, 8, 28, 8)
            addView(host); addView(port); addView(protocol); addView(barcode); addView(response)
        }
        val scroll = ScrollView(this).apply { addView(fields) }
        val dialog = AlertDialog.Builder(this).setTitle("Change shop IP / port")
            .setView(scroll).setNegativeButton("Cancel", null)
            .setNeutralButton("Test item", null).setPositiveButton("Save", null).create()
        adminDialog = dialog
        dialog.setCanceledOnTouchOutside(false)
        dialog.setOnDismissListener { adminOpen = false }
        fun values() = mapOf("host" to host.text.toString().trim(),
            "port" to port.text.toString().trim(), "protocol" to protocol.selectedItem.toString(), "barcode" to barcode.text.toString().trim())
        fun changed() {
            dialog.getButton(AlertDialog.BUTTON_POSITIVE)?.isEnabled = false
            response.text = "Values changed. Test the entered barcode before saving."
        }
        val watcher = object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) { }
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { changed() }
            override fun afterTextChanged(s: Editable?) { }
        }
        host.addTextChangedListener(watcher); port.addTextChangedListener(watcher); barcode.addTextChangedListener(watcher)
        protocol.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) { changed() }
            override fun onNothingSelected(parent: AdapterView<*>?) { changed() }
        }
        dialog.setOnShowListener {
            dialog.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            val test = dialog.getButton(AlertDialog.BUTTON_NEUTRAL)
            val save = dialog.getButton(AlertDialog.BUTTON_POSITIVE)
            save.isEnabled = false
            fun editable(enabled: Boolean) {
                host.isEnabled = enabled; port.isEnabled = enabled; protocol.isEnabled = enabled; barcode.isEnabled = enabled
                test.isEnabled = enabled
            }
            test.setOnClickListener {
                editable(false); save.isEnabled = false
                response.text = "Requesting barcode "+barcode.text.toString()+"…"
                shopConnectionChannel.invokeMethod("test", values(), object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        if (!dialog.isShowing || isFinishing || isDestroyed) return
                        editable(true)
                        val data = result as? Map<*, *>
                        response.text = listOfNotNull(
                            (data?.get("url") as? String)?.let { "GET $it/api/Main/"+barcode.text.toString() },
                            data?.get("statusCode")?.let { "HTTP $it" },
                            data?.get("message") as? String,
                            data?.get("response") as? String).joinToString("\n\n")
                        save.isEnabled = data?.get("ok") == true
                    }
                    override fun error(code: String, message: String?, details: Any?) {
                        if (!dialog.isShowing) return
                        editable(true); response.text = message ?: "Connection test failed."
                    }
                    override fun notImplemented() {
                        if (!dialog.isShowing) return
                        editable(true); response.text = "Connection test is unavailable."
                    }
                })
            }
            save.setOnClickListener {
                val selected = values()
                editable(false); save.isEnabled = false
                dialog.setCancelable(false)
                dialog.getButton(AlertDialog.BUTTON_NEGATIVE).isEnabled = false
                response.text = "Saving tested connection…"
                shopConnectionChannel.invokeMethod("save", selected, object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        shopConnection = selected
                        if (isFinishing || isDestroyed) return
                        dialog.dismiss()
                        Toast.makeText(this@MainActivity, "Shop connection saved. Reloading price checker.", Toast.LENGTH_LONG).show()
                        // Recreate the engine after persisting so old-server requests cannot
                        // replace products, adverts or logo on the newly configured screen.
                        recreate()
                    }
                    override fun error(code: String, message: String?, details: Any?) {
                        if (!dialog.isShowing) return
                        editable(true); dialog.setCancelable(true)
                        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).isEnabled = true
                        response.text = message ?: "Connection could not be saved. Test again."
                    }
                    override fun notImplemented() {
                        if (!dialog.isShowing) return
                        editable(true); dialog.setCancelable(true)
                        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).isEnabled = true
                        response.text = "Connection saving is unavailable."
                    }
                })
            }
        }
        dialog.show()
    }

    private fun showActions() {
        if (!owner) {
            showStandardDeviceActions()
            return
        }
        adminOpen = true
        val actions = arrayOf("Enable / resume kiosk", "Exit to device settings for maintenance", "Change admin password", "Check for updates", "Configure update server", "Shop connection (view / change)")
        val dialog = AlertDialog.Builder(this).setTitle("Networld maintenance")
            .setItems(actions) { _, which ->
                when (which) {
                    0 -> guarded {
                        lockKiosk {
                            Toast.makeText(this, "Kiosk enabled", Toast.LENGTH_LONG).show()
                        }
                    }
                    1 -> guarded {
                        maintenance = true
                        val manager = getSystemService(ACTIVITY_SERVICE) as android.app.ActivityManager
                        if (manager.lockTaskModeState != android.app.ActivityManager.LOCK_TASK_MODE_NONE) stopLockTask()
                        restrictions.forEach { policy.clearUserRestriction(admin, it) }
                        if (Build.VERSION.SDK_INT >= 23) policy.setStatusBarDisabled(admin, false)
                        startActivity(Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                    2 -> passwordDialog(true)
                    3 -> updates().checkUpdates()
                    4 -> updates().configure()
                    5 -> window.decorView.post {
                        if (activityResumed && !maintenance && !isFinishing && !isDestroyed) showShopConnection()
                    }
                }
            }.setNegativeButton("Cancel", null).create()
        adminDialog = dialog
        dialog.setCanceledOnTouchOutside(false)
        dialog.setOnDismissListener { adminOpen = false }
        dialog.show()
        dialog.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        dialog.window?.decorView?.postDelayed({ if (dialog.isShowing) dialog.dismiss() }, 60000)
    }

    private fun showStandardDeviceActions() {
        adminOpen = true
        val managedByAnotherAdmin = policy.isLockTaskPermitted(packageName)
        val actions = arrayOf(
            if (managedByAnotherAdmin) "Start managed kiosk (device manager approved)"
                else "Start screen pinning (user can exit)",
            "Stop kiosk / screen pinning",
            "Change admin password",
            "Check for updates",
            "Configure update server",
            "Shop connection (view / change)",
            "Open Android security settings"
        )
        val title = if (managedByAnotherAdmin) "Networld managed kiosk"
            else "Networld screen pinning (can be exited)"
        val dialog = AlertDialog.Builder(this).setTitle(title)
            .setItems(actions) { _, which ->
                when (which) {
                    0 -> window.decorView.post {
                        guarded {
                            val manager = getSystemService(ACTIVITY_SERVICE) as android.app.ActivityManager
                            if (manager.lockTaskModeState == android.app.ActivityManager.LOCK_TASK_MODE_NONE) {
                                if (!managedByAnotherAdmin) {
                                    Toast.makeText(this, "Confirm screen pinning in Android to continue", Toast.LENGTH_LONG).show()
                                }
                                startLockTask()
                            } else {
                                Toast.makeText(this, "Kiosk or screen pinning is already active", Toast.LENGTH_LONG).show()
                            }
                        }
                    }
                    1 -> guarded {
                        val manager = getSystemService(ACTIVITY_SERVICE) as android.app.ActivityManager
                        if (manager.lockTaskModeState != android.app.ActivityManager.LOCK_TASK_MODE_NONE) {
                            stopLockTask()
                        }
                    }
                    2 -> passwordDialog(true)
                    3 -> updates().checkUpdates()
                    4 -> updates().configure()
                    5 -> window.decorView.post {
                        if (activityResumed && !maintenance && !isFinishing && !isDestroyed) showShopConnection()
                    }
                    6 -> startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
                }
            }.setNegativeButton("Cancel", null).create()
        adminDialog = dialog
        dialog.setCanceledOnTouchOutside(false)
        dialog.setOnDismissListener { adminOpen = false }
        dialog.show()
        dialog.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        dialog.window?.decorView?.postDelayed({ if (dialog.isShowing) dialog.dismiss() }, 60000)
    }
}
