# Networld price checker: kiosk setup and support

This source copy is in C:\Users\netwo\Documents\ChatGPT\Price checker. The original project has not been modified.

## What is implemented

A mini Android Device Policy Controller (DPC) in the same APK, a default Home activity, allowlisted Lock Task Mode, suppressed system navigation/notifications, and restrictions on safe boot, factory reset from Settings, adding users, debugging and overlay windows. The screen stays awake while locked. Requires Android 7 or newer and Device Owner enrollment; manufacturer support must be verified on each Zebra/Adler model.

The invisible service area is the bottom-right 112 x 112 logical pixels of the app, across the price, advert, setup and error screens. Tap it five times within three seconds. It deliberately consumes touches in that small corner. A native Android password dialog opens. Taps outside the setup, password or maintenance dialog do not dismiss it; use its OK or Cancel button. The app does not contain a default password.

Password setup is available only after Device Owner enrollment. Use a unique password of exactly 8 characters per device. Save it in Networld's password vault against the device serial number. Only a random salt and PBKDF2-HMAC-SHA1 password verifier (210,000 iterations, 256 bits) are stored in app-private preferences. Android backup is disabled. Five failed attempts trigger a 60-second delay; penalties survive app restarts. The dialog prevents screenshots on supported Android builds. The hidden area itself is not a security boundary.

## Prepare a pilot device

Use a company-owned test device first. Record model, Android version, serial, scanner configuration, Wi-Fi/server settings and existing app signing certificate. Export any required price checker activation/configuration before a factory reset. Do not reset a working customer device without arranging its backup and maintenance window.

Only one Device Owner can exist. If Zebra EHS, an MDM, or another DPC already manages the device, consult that administrator. Do not attempt to replace its ownership. This implementation is the self-managed DPC route, not an integration with an existing MDM.

Factory-reset/enrollment requirements vary. The ADB steps below are a technician-controlled pilot method, not QR/zero-touch enrollment. No managed-provisioning QR flow is implemented in this APK. Android recommends managed enrollment for fleet deployments.

## Build and install

From the project folder:

```powershell
flutter pub get
flutter test
flutter build apk --debug
adb devices
adb install -r "build\app\outputs\flutter-apk\app-debug.apk"
```

A debug APK is for a supervised pilot only. The inherited project used the public Android debug signing key for release builds; this copy requires your private release signing configuration instead. Keep the original signing identity for updates to already installed devices. An incompatible signature cannot update the old app; do not uninstall without preserving data.

For release, create android/key.properties (excluded from source control):

```properties
storeFile=C:/secure-location/networld-price-checker.jks
storePassword=YOUR_KEYSTORE_PASSWORD
keyAlias=YOUR_ALIAS
keyPassword=YOUR_KEY_PASSWORD
```

Keep the keystore outside the repository, back it up securely, then run:

```powershell
flutter build apk --release --build-number=5
```

Choose a build number greater than the version installed on the devices. Use the release APK for deployment and retain that signing key for all updates.

## Enroll Device Owner

On a clean device without Google/work accounts or another owner, enable Developer options and USB debugging temporarily. Connect only a trusted Networld technician computer and approve its USB debugging prompt. Install the APK before running:

```powershell
adb shell dpm set-device-owner com.example.netpospricechecker/.KioskAdminReceiver
adb shell dumpsys device_policy
adb shell am start -n com.example.netpospricechecker/.MainActivity
```

Verify the Device Owner is com.example.netpospricechecker/.KioskAdminReceiver. Device Admin activation alone is insufficient. If enrollment fails due to accounts, setup state, or existing management, stop and use the model's supported reset/enrollment procedure; repeatedly granting ordinary app permissions will not solve it.

The package ID is intentionally unchanged to preserve compatibility with the old app. Do not rename it after enrolling devices.

## Set the password and enable kiosk

1. Complete the existing server/activation/scanner configuration. Remove any existing Android lock-screen PIN/password during technician setup, because a secure keyguard can prevent kiosk activation. Exit ordinary Android screen pinning before enabling this kiosk.
2. Tap the invisible bottom-right corner five times within three seconds.
3. On first use, set and confirm a unique 8-character Networld password.
4. Select Enable / resume kiosk.
5. Verify that Home, Back, Recents, navigation gestures, notification shade and external apps cannot escape the price checker.
6. Restart the device. The app is registered as its persistent default Home; verify it launches and locks again. Verify scanner operation and scanning while adverts are showing.

If Device Owner is missing, the hidden area explains that enrollment is required; it does not fall back to escapable screen pinning. If an Android policy call fails, an error is shown: do not leave that device in customer use until resolved. Activation waits up to five seconds for managed Lock Task Mode to be confirmed. The enable preference is saved after successful activation, and USB debugging is restricted last. A failed first activation attempts to clear partial restrictions and restore maintenance access. Errors identify the failed step. A retained Android screen PIN does not itself cause kiosk activation to fail, but can still require unlocking after reboot.

USB debugging is restricted when kiosk is enabled, including previously authorized ADB connections. Finish installation/enrollment checks beforehand. During authorized maintenance, debugging restrictions are temporarily cleared so a technician can service/update the app if USB debugging is enabled. Disable USB debugging after servicing.

## Authorized maintenance / exit

Tap the hidden corner five times, enter the device password, and select Exit to device settings for maintenance. Lock Task Mode and the restrictions owned by this app are released temporarily and Android Settings opens. Networld can service the device and access its normal system functions during this session.

The authenticated action menu closes after 60 seconds and is dismissed when the app leaves the foreground. A new password check is required to reopen it.

The app remains Device Owner and the default Home app. Returning to the price checker (including pressing Home), recreating the activity, or restarting the app/device re-applies kiosk mode if previously enabled. A maintenance session has no guaranteed time limit: keep the device attended until it is back in the price checker and locked. There is no unauthenticated external intent or channel method to disable kiosk.

To change the password, authenticate first and select Change admin password. There is no shared master password, password recovery backdoor or permanent disable button. If a password is lost, use your organization's approved vendor recovery/reset process; a hardware reset can erase app data. Device Owner removal/decommissioning is a separate technician/vendor procedure, not implemented as a customer-facing app action.

For an APK update, enter maintenance, install an APK with the same package and signing certificate and a higher version code, then reopen the app and confirm kiosk protection. Normal updates preserve the password and enabled state.

## Required acceptance checks on every supported model

- Correct owner enrollment, first password setup and mismatched/short-password rejection.
- Four taps do nothing; five within three seconds open authentication; delayed taps reset.
- Incorrect passwords do not exit; five failures delay further attempts, including after restarting the process.
- Correct password opens maintenance; Cancel leaves restrictions intact.
- System buttons, gestures, notification/quick settings, hardware shortcut keys and any scanner/vendor launch buttons cannot open other apps in kiosk mode.
- Scanning, product lookup, adverts, sound, network outage and existing activation/reconfiguration still work while locked.
- Native admin dialog is usable while adverts and scanner input are active.
- Home/return to app and reboot restore kiosk; test screen sleep/wake, power cycle, crash/process kill and signed APK update.
- Maintenance opens Settings, allows intended service work and returns reliably to locked operation.

Do not claim the unit is secured solely because the APK builds. Root access, unlocked bootloaders, physical recovery modes, forced power cycles, vendor-specific buttons and firmware defects need manufacturer/physical controls. This implementation blocks normal Android escape paths; it does not make the hardware physically tamper-proof. The first password setup must be completed by a trusted technician before the unit is accessible to customers.

## Android references

- https://developer.android.com/work/dpc/dedicated-devices
- https://developer.android.com/work/dpc/dedicated-devices/lock-task-mode
- https://developer.android.com/work/dpc/dedicated-devices/cookbook




## Verification of this implementation (24 October 2026)

- Flutter five-tap tests: 4 passed (threshold, timeout, expanded touch area, non-Android exclusion).
- Analysis of the new Flutter widget and its tests: no issues.
- Full app analysis found inherited warnings/deprecations; these are outside this kiosk change.
- Android debug APK: successfully built with Flutter 3.41.6, Gradle 8.14, AGP 8.11.1 and Kotlin 2.2.20.
- Packaged APK checked: com.example.netpospricechecker, versionCode 4, minimum Android API 24 (Android 7), target API 36.
- CC610 on Android 14: Device Owner enrollment succeeded. Pilot v2 reported an activation failure and USB diagnostics became unavailable after restrictions were applied. Pilot v3 compiles successfully with delayed lock confirmation, partial first-activation recovery, USB restrictions applied last, optional keyguard disabling and specific error messages. Activation on hardware is awaiting reconnection and retesting. Manufacturer firmware, system escape routes, reboot recovery, scanner behaviour and password/maintenance flow still require acceptance checks before rollout.
- No production-signed APK was generated; Networld must supply its private signing configuration for a production build.





Pilot v4 requires exactly eight characters for newly set or changed passwords. Existing passwords remain valid for authentication until changed. The maintenance option checks Android's actual lock state, including a partial activation with no saved enabled flag.
