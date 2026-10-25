param([int]$ExternalPort = 9015)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
$siteName = 'NetworldPriceCheckerUpdates'
$publicHost = 'amazonecloudserver.serveftp.com'
$bindingInfo = "192.168.3.246:8445:$publicHost"
$thumbprint = '920825E43495CCD639C1048A8D87948900CA4CD6'
$root = 'C:\Networld\PriceCheckerUpdates'
$site = Get-Website -Name $siteName
if (-not $site -or [IO.Path]::GetFullPath($site.physicalPath) -ne $root) { throw 'The dedicated update site was not found at the expected folder.' }
$cert = Get-Item -LiteralPath "Cert:\LocalMachine\WebHosting\$thumbprint"
if (-not $cert.HasPrivateKey -or $cert.NotAfter -le (Get-Date) -or -not ($cert.DnsNameList.Unicode -contains $publicHost)) { throw 'The public hostname certificate is unavailable, expired or does not match.' }
$existing = @(Get-WebBinding -Name $siteName -Protocol https | Where-Object { $_.bindingInformation -eq $bindingInfo })
if ($existing.Count -eq 0) {
    if (Get-WebBinding -Protocol https | Where-Object { $_.bindingInformation -eq $bindingInfo }) { throw 'Another website already owns this hostname binding.' }
    New-WebBinding -Name $siteName -Protocol https -IPAddress '192.168.3.246' -Port 8445 -HostHeader $publicHost -SslFlags 1
    $newBinding = Get-WebBinding -Name $siteName -Protocol https | Where-Object { $_.bindingInformation -eq $bindingInfo }
    $newBinding.AddSslCertificate($thumbprint, 'WebHosting')
} elseif ($existing[0].certificateHash -ne $thumbprint) {
    throw 'The update hostname binding already uses a different certificate. Nothing was replaced.'
}
$manifest = Get-Content -LiteralPath (Join-Path $root 'latest.json') -Raw | ConvertFrom-Json
if ($manifest.packageName -ne 'com.example.netpospricechecker') { throw 'Unexpected app in the update manifest.' }
$apkPath = ([Uri]$manifest.apkUrl).AbsolutePath
if (-not $apkPath.StartsWith('/apks/')) { throw 'Unexpected APK location.' }
$manifest.apkUrl = "https://${publicHost}:$ExternalPort$apkPath"
$target = Join-Path $root 'latest-public.json'
[IO.File]::WriteAllText($target, ($manifest | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Write-Output "Public HTTPS binding prepared. Manifest: https://${publicHost}:$ExternalPort/latest-public.json"
Write-Output 'The original latest.json, internal-IP certificate and CoreEdge port 8014 were not changed.'
Write-Output 'Router forwarding and an external-access firewall rule are still pending; this script does not open outside access.'
