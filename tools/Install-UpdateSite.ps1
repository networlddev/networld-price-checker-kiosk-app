param(
    [Parameter(Mandatory=$true)][ValidatePattern('^[A-Fa-f0-9]{40}$')][string]$CertificateThumbprint,
    [string]$SiteName = 'NetworldPriceCheckerUpdates',
    [string]$PoolName = 'NetworldPriceCheckerUpdatesPool',
    [string]$PhysicalPath = 'C:\Networld\PriceCheckerUpdates',
    [int]$Port = 8445,
    [string]$ListenAddress = '192.168.3.246'
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Open Windows PowerShell as Administrator.' }
$root = [IO.Path]::GetFullPath($PhysicalPath)
if ($root -ne 'C:\Networld\PriceCheckerUpdates') { throw 'This staging setup only writes to C:\Networld\PriceCheckerUpdates.' }
if (Test-Path -LiteralPath $root) { throw 'The destination already exists. Nothing was changed; contact Networld before continuing.' }
if (Test-Path "IIS:\Sites\$SiteName") { throw 'The update website already exists. Nothing was changed.' }
if (Test-Path "IIS:\AppPools\$PoolName") { throw 'The update application pool already exists. Nothing was changed.' }
if (Get-WebBinding | Where-Object { $_.bindingInformation -match ":${Port}:" }) { throw "IIS already has a binding on port $Port. Nothing was changed." }
if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) { throw "Port $Port is already in use. Nothing was changed." }
$sslPath = "IIS:\SslBindings\${ListenAddress}!${Port}"
if (Test-Path $sslPath) { throw 'The requested SSL binding already exists. Nothing was changed.' }
$certificate = Get-Item -LiteralPath "Cert:\LocalMachine\My\$CertificateThumbprint"
if (-not $certificate.HasPrivateKey -or $certificate.NotAfter -le (Get-Date) -or $certificate.FriendlyName -ne 'Networld Price Checker Updates') {
    throw 'Select the current dedicated Networld Price Checker Updates certificate.'
}
$source = Join-Path $PSScriptRoot 'server'
if (-not (Test-Path -LiteralPath (Join-Path $source 'latest.json'))) { throw 'Extract the complete server bundle before running setup.' }
$firewallName = 'NetworldPriceCheckerUpdates8445'
if (Get-NetFirewallRule -Name $firewallName -ErrorAction SilentlyContinue) { throw 'The update firewall rule already exists. Nothing was changed.' }
$createdSite = $false
try {
    New-Item -ItemType Directory -Path $root -Force | Out-Null
    Copy-Item -Path (Join-Path $source '*') -Destination $root -Recurse
    New-WebAppPool -Name $PoolName | Out-Null
    Set-ItemProperty "IIS:\AppPools\$PoolName" -Name managedRuntimeVersion -Value ''
    & icacls.exe $root /grant "IIS AppPool\${PoolName}:(OI)(CI)(RX)" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not grant read permission to the dedicated application pool.' }
    New-Website -Name $SiteName -PhysicalPath $root -ApplicationPool $PoolName -IPAddress $ListenAddress -Port $Port -Ssl | Out-Null
    $createdSite = $true
    New-Item -Path $sslPath -Value $certificate | Out-Null
    Set-WebConfigurationProperty -PSPath "IIS:\Sites\$SiteName" -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name enabled -Value $true
    New-NetFirewallRule -Name $firewallName -DisplayName 'Networld Price Checker Updates HTTPS (local subnet)' -Direction Inbound -Action Allow -Protocol TCP -LocalPort $Port -LocalAddress $ListenAddress -RemoteAddress LocalSubnet -Profile Any | Out-Null
    Start-Website -Name $SiteName
    Write-Output "Update site created: https://${ListenAddress}:$Port/latest.json"
    Write-Output 'Existing websites, bindings, certificates and application pools were not modified. No IIS restart was performed.'
} catch {
    if ($createdSite) { Stop-Website -Name $SiteName -ErrorAction SilentlyContinue }
    throw
}
