# Networld Price Checker — Quick Device Guide

Updated: 25 October 2026 | Current APK: v16

## Preparation

Use a trusted technician computer. Connect ONE device at a time.
Download/extract Android Platform Tools:
[Android Platform Tools](https://developer.android.com/tools/releases/platform-tools)
Put the supplied APK inside platform-tools and rename it price-checker.apk.
Open that folder, type powershell in File Explorer's address bar, press Enter.
On the device: enable Developer options (tap Build number 7 times), then USB
debugging. Connect USB and accept Allow USB debugging.
Already in kiosk? Five taps at bottom-right -> password -> Exit to device
settings for maintenance. KEEP SETTINGS OPEN while using USB.

**Run commands one at a time. Stop if any command fails.**

## 1. CHECK CONNECTION

```powershell
.\adb.exe devices
```

Continue only when the serial number shows "device".
"unauthorized": accept the prompt on the device. Empty list: check cable
and USB debugging. Kiosk restricts debugging until maintenance is opened.

## 2. INSTALL - CHOOSE ONE PATH

Update our existing kiosk build; keeps settings, password and enrollment:

```powershell
.\adb.exe install -r ".\price-checker.apk"
```

Fresh installation when no previous app exists:

```powershell
.\adb.exe install ".\price-checker.apk"
```

ONLY for an old legacy app with INSTALL_FAILED_UPDATE_INCOMPATIBLE:
Record its activation and server settings first. These commands ERASE the
old app's data and install the replacement:

```powershell
.\adb.exe uninstall com.example.netpospricechecker
.\adb.exe install ".\price-checker.apk"
```

Old and new apps use the SAME package ID shown above.
Do not uninstall an already enrolled kiosk app; update it instead.

## 3. ENROLL DEVICE OWNER - NEW/UNENROLLED DEVICES ONLY

```powershell
.\adb.exe shell dpm set-device-owner com.example.netpospricechecker/.KioskAdminReceiver
```

Must report "Success: Device owner set...".
Skip this for devices already successfully enrolled with our app.
Accounts or another management owner can prevent enrollment. If enrollment
or uninstall fails, stop and send the error; do not clear data or reset.

## 4. OPEN THE APP

```powershell
.\adb.exe shell am start -n com.example.netpospricechecker/.MainActivity
```

Complete activation/server setup if needed. Test an item before locking.
Use the SHOP SERVER'S IP/hostname and port, not localhost on the device.

## 5. ENABLE KIOSK / MAINTENANCE

Tap bottom-right 5 times within 3 seconds. Set/enter an exactly 8-character
Networld password. Save it securely against the device serial number.
Choose Enable / resume kiosk. USB debugging is then restricted.
Check Home, Back, notifications and gestures cannot escape. Restart the
device normally and test scanning again, including while an ad is showing.
Maintenance: five taps -> password -> Exit to device settings for maintenance.
Returning to the app or restarting restores kiosk if it was enabled.

## 6. VIEW / CHANGE THE SHOP CONNECTION (v16)

Five taps -> password -> Shop connection (view / change) -> Edit IP / port.
Enter host/IP, port and protocol. Test item defaults to 1111111, or the last
received barcode. You can enter another barcode, including 04051806.
Select Test item. Review HTTP status, response and any error message.
Save requires a valid item name and price from a successful test of the
current address. Saving reloads the app; activation/password are retained.
If scanning fails, check Last received barcode, character count and response
in the protected Shop connection panel.

## 7. ZEBRA DATAWEDGE - KEEP THE LEADING 0 FOR UPC-E0

In maintenance, open DataWedge. Edit the profile used by the price checker.
If no app-specific profile exists, check Profile0 (default).
Barcode input -> Configure scanner settings -> Decoder params -> UPC-E0.
Some versions show Decoder params directly within the profile.
Set:

- **Preamble:** Preamble Sys Char / System Character
- **Report Check Digit:** enabled
- **Convert UPCE0 to UPCA:** disabled
Return from the settings, then scan into a normal text field and the app.
Example: 04051806 must remain 04051806, not 4051806.
These settings apply to UPC-E0; they are not generic padding for all codes.
Apply them to the active app profile. Do not add guessed zeros in the app.
The app preserves received barcodes as text, including zeros and letters.
Zebra reference:
[Zebra UPC-E0 documentation](https://techdocs.zebra.com/datawedge/7-6/guide/input/barcode/#upce0)

No update server or port forwarding is required for this USB enrollment.
QR enrollment is not implemented in this build. APKs supplied here are pilot
builds; verify reboot, kiosk protection and scanning on each physical device.
