# Networld Price Checker

Flutter price checker with an Android Device Owner controller and password-protected kiosk maintenance.

For technician install/update/uninstall commands, enrollment and Zebra leading-zero settings, see [the quick device guide](docs/DEVICE_SETUP_QUICK_GUIDE.md).

The maintenance menu also supports downloading verified updates from a Networld HTTPS server. See [computer-free app updates](docs/APP_UPDATES.md) for the separate IIS staging setup, publishing procedure and pilot verification.

See [device setup and support](docs/KIOSK_SETUP.md) before enabling kiosk mode. The hidden administrator area is the bottom-right corner, tapped five times within three seconds. There is no default password; a trusted technician must enroll the device, set a unique password and explicitly enable kiosk.

Targets Android 7+ using Flutter 3.41.6. The current v16 pilot includes the responsive dashboard, full-screen adverts, preserved text barcodes, automatic company-logo refresh, and password-protected shop connection testing and editing.

Validation: 58 Flutter tests passed and the v16 profile APK built successfully. Physical-device reboot, scanner and kiosk acceptance checks are still required on each supported model; see the quick device guide.

```powershell
flutter pub get
flutter test
flutter build apk --profile
```

Debug and profile APKs are for supervised pilot tests. Profile builds avoid debug-mode startup overhead. Release builds require Networld's private signing configuration in android/key.properties. Device Owner enrollment and physical-model acceptance testing are separate from installing an APK.
