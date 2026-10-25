$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
$siteName = 'NetworldPriceCheckerUpdates'
$publicHost = 'amazonecloudserver.serveftp.com'
$address = '192.168.3.246'
$port = 9015
$thumbprint = '920825E43495CCD639C1048A8D87948900CA4CD6'
$targetBinding = "${address}:${port}:$publicHost"
$site = Get-Website -Name $siteName
if (-not $site -or [IO.Path]::GetFullPath($site.physicalPath) -ne 'C:\Networld\PriceCheckerUpdates') { throw 'The dedicated price-checker update site was not found.' }
$certificate = Get-Item -LiteralPath "Cert:\LocalMachine\WebHosting\$thumbprint"
if (-not $certificate.HasPrivateKey -or $certificate.NotAfter -le (Get-Date) -or -not ($certificate.DnsNameList.Unicode -contains $publicHost)) { throw 'The hostname certificate is not usable.' }
$ownBinding = @(Get-WebBinding -Name $siteName -Protocol https | Where-Object { $_.bindingInformation -eq $targetBinding })
if ($ownBinding.Count -eq 0) {
    if (Get-WebBinding | Where-Object { $_.bindingInformation -match ':9015:' }) { throw 'Port 9015 already has an IIS assignment. Nothing was replaced.' }
    if (Get-NetTCPConnection -LocalPort 9015 -State Listen -ErrorAction SilentlyContinue) { throw 'Another service is listening on port 9015. Nothing was replaced.' }
    foreach ($sslArgument in @("hostnameport=${publicHost}:9015", 'ipport=192.168.3.246:9015', 'ipport=0.0.0.0:9015')) {
        $sslDetails = & netsh.exe http show sslcert $sslArgument 2>&1
        if ($LASTEXITCODE -eq 0) { throw "An SSL registration already uses $sslArgument. Nothing was replaced." }
    }
    New-WebBinding -Name $siteName -Protocol https -IPAddress $address -Port $port -HostHeader $publicHost -SslFlags 1
    $newBinding = Get-WebBinding -Name $siteName -Protocol https | Where-Object { $_.bindingInformation -eq $targetBinding }
    $newBinding.AddSslCertificate($thumbprint, 'WebHosting')
} elseif ($ownBinding[0].certificateHash -ne $thumbprint) {
    throw 'The existing updater binding uses a different certificate. Nothing was replaced.'
}
$ruleName = 'NetworldPriceCheckerUpdatesPublicPort9015-LAN'
if (-not (Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name $ruleName -DisplayName 'Networld Price Checker HTTPS 9015 - LAN verification' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 9015 -LocalAddress $address -RemoteAddress LocalSubnet -Profile Any | Out-Null
}
Write-Output "Public hostname is now available internally at https://${publicHost}:9015/latest-public.json"
Write-Output 'Original internal port 8445 and CoreEdge port 8014 were not modified. No IIS restart was performed.'
Write-Output 'External router forwarding and external firewall access are still pending.'
