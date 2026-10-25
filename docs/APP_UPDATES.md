# Networld updates without a computer

## Scope and staging address

The password-protected Networld maintenance menu now includes Check for updates and Configure update server. The default staging manifest is https://192.168.3.246:8445/latest.json.

The staging server is a private LAN address. Devices at customer sites need a route/VPN to this network; a private 192.168 address is not an internet update service. For general rollout, publish this same folder on a dedicated Networld HTTPS hostname reachable by the devices, then configure that address in the admin menu. No API or database changes are required.

## Independent server setup

The supplied installer creates ONLY a new IIS website NetworldPriceCheckerUpdates, a new application pool NetworldPriceCheckerUpdatesPool, folder C:\Networld\PriceCheckerUpdates, an HTTPS binding on 192.168.3.246:8445 and a firewall rule limited to the local subnet. It does not change Al Matjar, its application pool, its port 443 binding, or any other existing website. It does not run IISRESET. It refuses to proceed if its destination, site, pool, port or firewall rule already exists.

The dedicated staging certificate was created on NETWORLD-TECH. Its SHA-1 thumbprint is A53E23D4877E24C9252D8F924B2A1323693461F3. Its private key is non-exportable and remains on the server. Only its public certificate is included in the Android app, scoped to 192.168.3.246 and networld-tech. Normal TLS hostname, date and certificate checks remain active. This certificate expires on 24 October 2027; ship overlapping old/new trust in an app update BEFORE expiry or replacement. Never replace the certificate before the devices trust the replacement.

1. Extract the complete server ZIP into C:\Networld\PriceCheckerUpdateSetup on NETWORLD-TECH. Install-UpdateSite.ps1 must be directly in that folder, with its server subfolder beside it.
2. Open Windows PowerShell as Administrator on the server.
3. Run this one command:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Networld\PriceCheckerUpdateSetup\Install-UpdateSite.ps1" -CertificateThumbprint A53E23D4877E24C9252D8F924B2A1323693461F3
```

The command creates only the new resources described above. It stops on conflicts; report the error instead of deleting/reconfiguring existing sites. If creation fails after some new resources are created, the new site is stopped and the error is returned. Existing sites are not rolled back or restarted.

## Initial app installation and pilot

Build 5 introduces the updater. Install it once over the existing pilot app through authorized maintenance, keeping the same signing key and package. This one-time bootstrap installation still uses the existing update method. Do not clear storage or uninstall.

The server bundle contains a signed pilot build 6 of the same application, plus its version/checksum metadata. Build 6 only advances the build number, allowing an end-to-end update test from build 5. Both are debug-signed PILOT builds; they are not production releases.

On the CC610:

1. Open the price checker. Use the hidden five-tap corner and the existing 8-character password.
2. Choose Check for updates. It should offer build 6.
3. Choose Download and install. Keep power and Wi-Fi connected. No computer or USB debugging is needed for this operation.
4. Confirm the app returns and reports successful installation. Check for updates again: it should report build 6 is current.
5. Confirm the password, activation, server settings, scanner, price lookup, adverts and kiosk restrictions survived.
6. Test authorized maintenance exit, return to kiosk and power-cycle recovery.

The update flow keeps kiosk restrictions in place. It does not open a browser, file manager or Android Settings. Some vendor firmware or app update-ownership configurations can require Android installation confirmation. If that happens, this pilot conservatively cancels the install and reports the reason instead of opening system screens or silently releasing kiosk. That model needs a tested management/installer integration before deployment.

## Publishing future updates

On the Networld build computer, build an APK with a greater build number and the SAME signing certificate as the installed app. For example, after the pilot test uses build 6, the next build must be 7 or above.

The publishing script reads the package and version from the actual APK, calculates SHA-256 and file size, and writes latest.json. It accepts the universal APK format; split APK/AAB installation is not implemented.

```powershell
.\tools\Prepare-Update.ps1 -ApkPath '.\build\app\outputs\flutter-apk\app-release.apk' -OutputDirectory '.\work\next-update' -PublicBaseUrl 'https://192.168.3.246:8445'
```

Copy the newly generated APK into C:\Networld\PriceCheckerUpdates\apks on the server FIRST. Then replace C:\Networld\PriceCheckerUpdates\latest.json with the new manifest LAST. Replacing the manifest before uploading the APK can cause a temporary download failure. Do not remove older APKs while downloads may still be in progress. IIS restart is not required for publishing.

The phone/tablet workflow is then: five taps, password, Check for updates, Download and install.

## Verification and failure handling

The app requires HTTPS, refuses redirects, restricts an APK to the manifest server's host and port, caps metadata at 64 KB and APKs at 256 MB, checks available disk space, checks the exact downloaded length and SHA-256, verifies package ID, installed signing certificates, minimum Android version and strictly increasing versionCode, then submits an Android PackageInstaller session. Android also validates the APK before committing it. Signing key rotation is deliberately rejected by this pilot; production migration needs a separate plan.

A failed download, mismatched APK or incompatible signing key leaves the installed app untouched. Cancellation is available during checking/download; it is disabled when installation begins. Loss of Wi-Fi can be retried from the menu. The app does not clear storage, remove Device Owner or remove kiosk policies during updating.

Testing before rollout must cover: wrong checksum, wrong signing key, wrong package, older/same version, insufficient storage, download cancellation, interrupted connectivity, actual installation result, return to kiosk, reboot and persistence of all app settings. Automated policy tests cover key rejection cases; actual PackageInstaller behavior and TLS trust need the CC610 pilot test.

A correctly signed malicious release could still run with Device Owner privileges. Protect the production signing key and restrict write access to the update folder. The pilot debug signing key must not be used for unattended customer rollout.

## Public hostname preparation

The public-hostname certificate is Let's Encrypt certificate 920825E43495CCD639C1048A8D87948900CA4CD6 in LocalMachine\WebHosting. Public HTTPS uses a separate SNI binding on internal port 9015 because the IP-based staging certificate was selected when sharing port 8445. The original private-IP port 8445 remains operational; CoreEdge remains on 8014. A hostname alias was previously added on 8445 but is not used for public updates.

On 24 October 2026, verified through the internal server address with the public SNI hostname: https://amazonecloudserver.serveftp.com:9015/latest-public.json returned build 6 with a matching public-hostname APK URL and valid system-trusted HTTPS. Private-IP updater 8445 still returned HTTP 200 and CoreEdge 8014 still returned the same HTTP 404 response at its root. The public DNS route to port 9015 timed out; outside-network availability is not yet established.

The server has a LAN-only firewall rule for 9015. An external-access rule and router TCP forwarding are still required. If external port 9015 is approved, the mapping is TCP external 9015 -> 192.168.3.246:9015 (not port 8445). If IT chooses another external port, regenerate latest-public.json with that external port in apkUrl and configure the app's manifest URL accordingly. Keep original latest.json for the private-IP flow.

The certificate renewal process must also renew/rebind the public updater's port 9015. Merely renewing CoreEdge's port 8014 must not be assumed to update this new binding.
