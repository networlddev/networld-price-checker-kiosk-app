param(
    [Parameter(Mandatory=$true)][string]$ApkPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [string]$PublicBaseUrl = 'https://192.168.3.246:8445',
    [string]$AaptPath
)
$ErrorActionPreference = 'Stop'
$baseUri = [Uri]$PublicBaseUrl
if ($baseUri.Scheme -ne 'https' -or $baseUri.UserInfo -or $baseUri.Query -or $baseUri.Fragment) {
    throw 'Use an HTTPS base address without credentials, query or fragment.'
}
if (-not $AaptPath) {
    $sdkRoot = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\sdk' }
    $AaptPath = Get-ChildItem -LiteralPath (Join-Path $sdkRoot 'build-tools') -Filter aapt.exe -Recurse |
        Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $AaptPath) { throw 'Supply -AaptPath pointing to Android SDK aapt.exe.' }
$apk = Get-Item -LiteralPath $ApkPath
$badging = & $AaptPath dump badging $apk.FullName
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect APK metadata.' }
$packageLine = $badging | Where-Object { $_ -like 'package:*' } | Select-Object -First 1
if ($packageLine -cnotmatch "^package: name='com.example.netpospricechecker' versionCode='(\d+)' versionName='([^']+)'") {
    throw 'This APK is not the Networld price checker.'
}
$versionCode = [long]$Matches[1]
$versionName = $Matches[2]
if ($apk.Length -gt 268435456 -or $apk.Length -le 0) { throw 'APK must be between 1 byte and 256 MB.' }
$hash = (Get-FileHash -LiteralPath $apk.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
$apkName = "price-checker-$versionCode-$($hash.Substring(0,12)).apk"
$destination = [IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Path (Join-Path $destination 'apks') -Force | Out-Null
$publishedApk = Join-Path (Join-Path $destination 'apks') $apkName
if ([IO.Path]::GetFullPath($apk.FullName) -ne $publishedApk) {
    Copy-Item -LiteralPath $apk.FullName -Destination $publishedApk -Force
}
$manifest = [ordered]@{
    schemaVersion = 1
    packageName = 'com.example.netpospricechecker'
    versionCode = $versionCode
    versionName = $versionName
    apkUrl = "$($PublicBaseUrl.TrimEnd('/'))/apks/$apkName"
    sizeBytes = $apk.Length
    sha256 = $hash
}
$temporaryManifest = Join-Path $destination 'latest.json.new'
[IO.File]::WriteAllText($temporaryManifest, ($manifest | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
Move-Item -LiteralPath $temporaryManifest -Destination (Join-Path $destination 'latest.json') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'update-web.config') -Destination (Join-Path $destination 'web.config') -Force
Write-Output "Prepared build $versionCode in $destination. Upload apks first and latest.json last."
